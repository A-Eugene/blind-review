#!/usr/bin/env bash
# Claude Code: copy the skill into its own folder under ~/.claude/skills.
# Copies, never symlinks.
set -eu; cd "$(dirname "$0")"
dest=~/.claude/skills/blind-review
mkdir -p "$dest"
cp SKILL.md "$dest"/
echo "installed: $dest"
echo "To load it reliably, add this line to the \"Skills to load\" block in ~/.claude/CLAUDE.md:"
echo "- blind-review: before committing a design, an analysis, a test or a verdict that is costly to reverse, and wherever a project's CLAUDE.md names it."
