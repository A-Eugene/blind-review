#!/usr/bin/env bash
# Keeps installed Claude Code skills at the main branch of their source repositories.
#   update.sh                              the hook, on SessionStart and UserPromptSubmit
#   update.sh register <skill dir> [args]  called by a skill's install.sh, from its repository
# Every skill ships this file. One copy per machine runs, in ~/.claude/skill-updates, and serves
# all of them. Raise version on every change: an install never replaces a newer copy.
version=1
export GIT_TERMINAL_PROMPT=0 GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=20
export GCM_INTERACTIVE=never GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh} -oBatchMode=yes"
skills=$HOME/.claude/skills
state=$HOME/.claude/skill-updates

run_hook() {
  mkdir -p "$state/sessions"
  tell_session_what_changed
  is_newer_than_10_minutes "$state/checked" && return
  [ -n "$(find "$state/lock" -maxdepth 0 -mmin +10 2>/dev/null)" ] && rmdir "$state/lock" 2>/dev/null
  mkdir "$state/lock" 2>/dev/null || return
  touch "$state/checked"
  check_every_skill </dev/null >"$state/log" 2>&1 &
}

is_newer_than_10_minutes() { [ -n "$(find "$1" -maxdepth 0 -mmin -10 2>/dev/null)" ]; }

tell_session_what_changed() {
  # A session's file holds the SKILL.md checksums it was last told about.
  local session seen now changed=
  session=$(grep -o '"session_id" *: *"[A-Za-z0-9_-]*"' | head -1 | sed 's/.*"\(.*\)"$/\1/')
  [ -n "$session" ] || return
  seen=$state/sessions/$session
  # During an install a SKILL.md can be half written, so the next prompt looks again.
  [ -f "$seen" ] && [ -d "$state/lock" ] && return
  now=$(checksum_every_skill)
  if [ -f "$seen" ]; then
    changed=$(printf '%s\n' "$now" | grep -vxFf "$seen" | cut -d' ' -f3- | paste -sd, - | sed 's/,/, /g')
  fi
  printf '%s\n' "$now" > "$seen"
  [ -z "$changed" ] || echo "Skills updated on disk since this session last read them: $changed. For each one already loaded in this conversation, load it again with the Skill tool before you reply. The new text replaces the old. Ignore the ones that are not loaded."
}

checksum_every_skill() {
  local dir
  for dir in "$skills"/*/; do
    dir=${dir%/}
    [ -f "$dir/.source" ] && [ -f "$dir/SKILL.md" ] && echo "$(cksum < "$dir/SKILL.md") ${dir##*/}"
  done
}

check_every_skill() {
  trap 'rmdir "$state/lock"' EXIT
  find "$state/sessions" -type f -mtime +30 -delete
  local dir
  for dir in "$skills"/*/; do
    [ -f "$dir/.source" ] && (update_skill "${dir%/}")
  done
}

update_skill() {
  local dir=$1 name=${1##*/} source installed latest tmp
  source=$(cat "$dir/.source"); installed=$(cat "$dir/.commit" 2>/dev/null)
  case $installed in *-dirty) echo "$name: installed from uncommitted changes, left alone"; return ;; esac
  latest=$(git ls-remote "$source" HEAD | cut -f1)
  [ -n "$latest" ] || { echo "$name: cannot read $source"; return; }
  [ "$latest" != "$installed" ] || { echo "$name: up to date"; return; }
  # One try per version per day, so an unpushed or failing install is not cloned every 10 minutes.
  [ -z "$(find "$dir/.tried" -mmin -1440 2>/dev/null)" ] || [ "$(cat "$dir/.tried")" != "$installed $latest" ] || { echo "$name: $latest was tried already"; return; }
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  git clone -q "$source" "$tmp/repo" && cd "$tmp/repo" || { echo "$name: clone failed"; return; }
  echo "$installed $latest" > "$dir/.tried"
  if [ -n "$installed" ] && ! git merge-base --is-ancestor "$installed" HEAD; then
    echo "$name: installed commit $installed is not on main, left alone"; return
  fi
  [ -f "$dir/.install" ] || echo ./install.sh > "$dir/.install"
  bash "$dir/.install" && echo "$name: updated to $latest" || echo "$name: install of $latest failed"
}

register() {
  local dir=$1 commit running=0; shift
  if ! commit=$(git rev-parse HEAD 2>/dev/null) || ! git remote get-url origin > "$dir/.source" 2>/dev/null; then
    rm -f "$dir/.source"; echo "auto-update: off, because this folder is not a git clone"; return
  fi
  [ -z "$(git status --porcelain)" ] || commit=$commit-dirty
  mkdir -p "$state"
  wait_for_register_lock
  [ ! -f "$state/update.sh" ] || running=$(sed -n 's/^version=//p' "$state/update.sh")
  if [ "$running" -le "$version" ]; then
    cp update.sh "$state/update.sh.new"; mv -f "$state/update.sh.new" "$state/update.sh"
  fi
  register_hook "$HOME/.claude/settings.json" "bash \"$state/update.sh\""
  echo "${INSTALL_ENV:+$INSTALL_ENV }./install.sh${*:+$(printf ' %q' "$@")}" > "$dir/.install"
  rm -f "$dir/update.sh"
  # Last, because this marks the install as finished.
  echo "$commit" > "$dir/.commit"
}

wait_for_register_lock() {
  # Several skills can install at once. A lock still held after 20 seconds belongs to a dead install.
  local try
  for try in $(seq 100); do
    if mkdir "$state/register.lock" 2>/dev/null; then break; fi
    sleep 0.2
  done
  trap 'rmdir "$state/register.lock" 2>/dev/null || true' EXIT
}

register_hook() {
  # Adds the hook to both events and removes the per-skill update.sh hooks it takes over.
  perl -MJSON::PP -MCwd=realpath -e '
    my ($path, $command) = @ARGV;
    my $json = JSON::PP->new->utf8->pretty->canonical->indent_length(2);
    my $d = {};
    if (-e $path) { local $/; open my $f, "<", $path or die "$path: $!"; $d = $json->decode(<$f>) }
    my $before = $json->encode($d);
    my $h = $d->{hooks} //= {};
    if ($h->{SessionStart}) {
      for my $e (@{$h->{SessionStart}}) {
        $e->{hooks} = [grep { ($_->{command} // "") !~ m{/\.claude/skills/[^/]+/update\.sh"?$} } @{$e->{hooks} || []}];
      }
      $h->{SessionStart} = [grep { @{$_->{hooks}} } @{$h->{SessionStart}}];
    }
    for my $event (qw(SessionStart UserPromptSubmit)) {
      next if grep { ($_->{command} // "") eq $command } map { @{$_->{hooks} || []} } @{$h->{$event} || []};
      push @{$h->{$event}}, {hooks => [{type => "command", command => $command}]};
    }
    my $after = $json->encode($d);
    exit if $after eq $before;
    # Written beside the real file and renamed, so no reader sees half a file.
    my $file = -e $path ? realpath($path) : $path;
    open my $f, ">", "$file.new" or die "$file.new: $!"; print $f $after; close $f or die "$file.new: $!";
    chmod((stat $file)[2] & 07777, "$file.new") if -e $file;
    rename "$file.new", $file or die "$file: $!";
    print "auto-update: registered in $path\n";
  ' "$@"
}

case ${1:-} in register) shift; set -eu; register "$@" ;; *) run_hook ;; esac
exit 0
