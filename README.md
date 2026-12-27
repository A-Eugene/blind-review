# blind-review

A Claude Code skill that has a fresh subagent check your agent's work before it
is committed.

An agent that reviews its own design does so in the context that made the
mistake, so it tends to agree with itself. A new subagent that never saw the
reasoning can disagree.

## How it works

The skill picks one of three modes:

| Mode | Used for | What the reviewer sees |
|---|---|---|
| One call | A change to a rule or instruction file, a verdict, advice to spend money | Your own words and the draft, without the author's reasons |
| Two calls | A design, an analysis or a test that costs a day or more to undo | First only your question and the inputs. It gives its own answer, then compares it with the author's version |
| No review | A lookup, a status answer, arithmetic, a change you dictated word for word | Nothing |

The author then settles each difference or asks you about it. The commit message
names what the review changed and what was kept, with the reason.

For results that come from code, a second fresh subagent can rebuild the result
from the committed spec alone. The two outputs must match before the result is
committed.

[`SKILL.md`](SKILL.md) holds the full rules.

## Example

You ask, "Should we cache these API responses?" The agent starts a reviewer with
that question and the code, and writes its own design while the reviewer works.
Say the agent designs a cache that expires after an hour, and the reviewer
answers that the prices in the response change every minute. The comparison shows
that difference before the design is committed.

## Install

```bash
git clone https://github.com/A-Eugene/blind-review && blind-review/install.sh
```

`install.sh` copies the skill into `~/.claude/skills/blind-review`. For one
repository only, copy `SKILL.md` into its `.claude/skills/blind-review/`.

`install.sh` also turns on auto-update, through one hook that serves every skill installed this way (`~/.claude/skill-updates/update.sh`). When a session starts or you send a message, it checks GitHub in the background, at most once every 10 minutes per machine. When `main` has moved past the installed commit, it reinstalls with the same command. The next message in an open session tells Claude to load the skill again if its text changed. An install from uncommitted or unpushed changes is left alone. The result of the last check is in `~/.claude/skill-updates/log`.

To have Claude load it without being asked, add this to `~/.claude/CLAUDE.md`:

```
## Skills to load
- blind-review: before committing a design, an analysis, a test or a verdict that is costly to reverse, and wherever a project's CLAUDE.md names it.
```

You can also type `/blind-review` followed by what to review.

## Limits

- Each review runs at least one extra subagent on your session's model, so it
  uses more of your quota.
- The reviewer is the same model family as the author, so their agreement is not
  proof.
- The skill needs a harness that can start a fresh subagent. Without one, it
  tells the agent to say that the review could not run.
