---
name: blind-review
description: Have a fresh subagent that never saw your reasoning check your work. One call reviews a draft against the owner's words. Two calls have the reviewer answer the question before it reads yours. Use it before committing a change to a rule or instruction file, a verdict, advice to spend money, or a design, an analysis or a test that is costly to reverse, and wherever a project's CLAUDE.md or AGENTS.md names it. Includes an independent recompute, where a second fresh subagent rebuilds a result from the committed spec alone and the two outputs must match.
---

# blind-review

A session cannot check its own design. The check runs in the context that made the mistake, so it
agrees with its own reasoning. A subagent that never saw that reasoning can disagree.

## Reviewers

- Start each reviewer with the Agent tool as a new subagent. Never use a fork: a fork inherits the
  author's context.
- Never reuse a reviewer for a later review. A reviewer that has seen earlier results is not blind.
- Start each reviewer on the session's model, and pass `effort` equal to the session's own effort
  level when the session can read it. Otherwise leave `effort` unset.
- In the two-call mode, call 1 needs only the owner's question and the inputs, so start it as soon as the question is set
  and let it run while the author writes their version.

## Choose the mode

- **One call** for a change to a rule or instruction file, a verdict, or advice to spend money. The
  reviewer reads the owner's words and the author's draft together.
- **Two calls** for a design, an analysis or a test that costs a day of work or more to undo. The
  reviewer answers before it sees the author's version.
- **No review** for a lookup, a status answer, arithmetic, or a change the owner dictated word for
  word.

When a project's own instructions describe the review, follow those.

## One call

The brief holds:

- the owner's messages that led to the draft, quoted word for word
- the path to the draft, marked as not applied
- the files and line ranges to read, so that the reviewer does not search the project
- a word limit for the report

The brief never holds the author's reasons or the author's own doubts about the draft.

The reviewer changes nothing. It returns each problem, most serious first, with its reason and the
wording it suggests. It checks every number by calculation, whether each step can do the job the
draft gives it, and whether two readers could apply it differently. It also says what the draft
leaves out that the owner needs to decide, and which claims it did not check.

The author recomputes the numbers a decision rests on before passing them to the owner.

## Two calls: the reviewer answers first

The brief holds:

- the owner's question, quoted word for word from the owner's message
- the inputs: the files, the data or the system the question is about
- what the project's CLAUDE.md says the reviewer must return

The brief never holds the author's answer, the author's paraphrase of the question, or an expected
result.

The reviewer:

1. Restates the owner's question in its own words, and says what kind of answer it asks for.
2. Follows every instruction in its context.
3. Opens nothing the project lists as off limits until it has returned its answer.
4. Returns its own answer. A number in it comes from code it ran, and it returns that code. A
   number from reasoning alone is marked as such.

## Two calls: the reviewer compares

Send the same subagent, by its id with SendMessage, the path to the author's version. It lists each
difference between the two, with its reason. It also lists each instruction in its context that the
author's version breaks. It may now open what was off limits.

Keep the two calls separate. In one call, the reviewer can read the author's version before
writing its own.

When the harness cannot send a message to a running subagent, start a new subagent for call 2.
Give it the reviewer's call 1 answer as text, plus the path to the author's version.

## Say whether a review ran

A reply that reports a test result or gives a verdict ends with one of these lines:

- `Blind review: yes, it changed <what>.`
- `Blind review: no, because <reason>.`

## Settle every difference

- The author settles each difference or puts it to the owner before committing.
- The commit message names what the review changed, and each difference kept with its reason.

## Recompute

When a result comes from code the author wrote, or when the project's CLAUDE.md asks for one, a
second fresh subagent gets only the committed spec and
the inputs, writes its own code, and computes the result. Both outputs must match on a fixed sample
before the result commits. A mismatch is a bug in one of them until shown otherwise.

## Without subagents

When the harness cannot start a fresh subagent, the review cannot run. Say so in the reply, with the
reason. Never run the review in the author's own context and call it blind.

## Limits

The reviewers are the same model family as the author, so their agreement is not proof.
