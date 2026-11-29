# Planning: Steps 1 and 2

Read this at a playbook's plan step.

## Step 1: gather facts, cheaply

Fewer than about 3 lookups in files you know: read them yourself. Otherwise spawn `researcher`
(`agents/researcher.md`, `haiku`, effort `low`) for search, and do judgement across many files
yourself, by range. Always pass `model` and `effort`, and ask for at most 30 lines back: paths
with line ranges and the facts, never file contents. Where no `researcher` agent is installed,
use `Explore` with `haiku` and `low`. Learn from long-established, widely used projects, and
name the ones you read.

## Step 2: one plan file, one round of questions, one yes

**Research (Step 1) ends before the first question. Then every open question goes out in one
round, and the yes to its last question starts the build. After that no question re-opens the
approved plan.** Work the user adds mid-run is asked at once (`references/added-work.md`).

Do a **decision sweep**: walk every decision the task and each unit's implementation will hit.
Sort each as **load-bearing** (changes a contract, behaviour the user would notice or a recorded
decision, or is expensive to undo) or **reversible** (naming, placement, wording, a cheap edge
case).

Write one plan file, `~/.claude/plans/<repo>-<run>.md`, in this order (`references/plan-contract.md`):

- `## Problem`, `## Solution` (from the user's side), `## Stories` (optional for one slice),
  `## Decisions`, `## Testing`, `## Out of scope`, `## Done when`, and `## Not yet specified`
  when something is open
- each unit as a slice block, with what depends on what; units that touch the same file are
  sequenced
- each unit's model and effort, and why
- the pilot unit (Step 6), when there are 4 or more
- the facts you are handing down
- the surfaces the batch checks (Step 8) and Step 9 will QA, or why the run skips QA and which
  check replaces it
- every reversible call, with its default
- the landing route: repo, base branch, working branch, commit split, push and PR target, who
  merges
- what the run pre-authorizes: dependencies to add, files to delete, any command the user would
  otherwise be asked about
- every load-bearing decision, as a question with its options, your recommendation
  (worded so that answering "yes" accepts it) and an `Answer:` line

Give the user the file's path, then ask in one round: the forms (AskUserQuestion) back to back,
at most four questions per form, highest leverage first, and no work between forms. Write each
answer back to its `Answer:` line. A change the user did not ask for that alters behaviour they
would notice, or reverts or rewrites earlier work, is load-bearing however cheap it is to undo,
and gets its own question. Fixes for defects found along the way stay automatic.

The last form carries the reversible calls with their defaults and the landing route, and its
last question is the approval of the plan as written. There is no other approval stop.

**Under Codex** there is no `AskUserQuestion`. Put every question in one reply, numbered, each
with its recommendation worded so that answering "yes" accepts it; the last numbered question
lists the reversible calls and the landing route and asks for approval. Write each answer back
to its `Answer:` line when the user replies.

Run `plan-lint check <plan>` (`scripts/plan-lint`) before the first question and fix every
problem it prints. On a yes to the approval, write the answers into each `Answer:` line, run
`plan-lint approve <plan>`, which stamps the plan with a hash, and start the build in the same
session. A later edit voids the approval: show the user the change and approve again.

During the run, a load-bearing question that turns up becomes a `parked` row in the decision log
(`references/plan-contract.md`), with its options and recommendation; only the units it touches
park (see "When a builder parks or fails").

Resuming an approved plan or a handoff needs no re-approval. Splitting new work does. A plan
approved before `plan-lint` existed carries no stamp: on the user's yes, run `plan-lint approve`
again, and `plan-lint verify` passes from then on.

### Plan and build in one session

- **One session plans, asks and builds**: Step 1, Step 2 at effort `high` (`xhigh` for a hard
  design), then Steps 3 to 10 from the plan file. It never re-opens an answered question.
- **Hand off through `context-transfer`, pointing at the plan file and the run folder, only when
  the context passes about 150K tokens, or the harness, the directory or the person changes.**
  If `context-transfer` isn't offered, the install is broken: say so and ask the user to re-run
  `install.sh`. The session knows its size from a Countersign context note or the status line. Update the run
  folder first. A PR ends when its work is done, not at a handoff: unfinished work goes on in the
  same branch and PR in the next session.
- **Work bigger than one PR**, or past about twelve questions, becomes phases: one index plan,
  `~/.claude/plans/<repo>-<programme>/index.md`, lists them, and each phase is one PR with its own
  run folder (`references/run-folder.md`).

### When a Countersign context note arrives

A message that opens "Context note from Countersign, the user's approval app" gives this session's
context size and what the user chose for it.

- **Compact after this step:** finish the unit in hand, bring the run folder up to date (unit
  statuses, landed SHAs, open questions), then list what the summary must keep. The run folder is
  what survives the compaction.
- **Hand off, or the stop:** brief nothing new and spawn nothing. Let builders already running hand
  back, land what is ready, and leave the rest in its worktree. Never remove, reset or force a
  worktree, branch or uncommitted change for the handoff: the next session picks them up. Record
  each unit's status, worktree path and branch in the run folder, then hand off through
  `context-transfer`.
- **Any other context note** is answered at the next unit boundary and never stops a builder.

No decider subagent: a subagent can't hold a dialogue with the user, so every question would pass
back through you, and the research would be paid twice.
