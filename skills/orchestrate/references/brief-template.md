# Brief template

Adapt it to the repo and stack.

```
You are implementing ONE unit in <repo> (<stack in one line>), in YOUR OWN git worktree cut from
the orchestrator's branch; nobody else edits it. First run `git log -1 --oneline`: it must be
<integration tip SHA> or a later commit of <branch>. If not, stop and report.

You do NOT commit. Git is read-only for you: no commit, branch, reset, stash, checkout or
cherry-pick. The orchestrator lands your changed files and commits them.

FIRST, read: <the repo's instruction files>. Then read ONLY what "Read only" lists; open other
files only when a compile error or a failing test sends you there. Fixtures, snapshots and
generated JSON: read only the line ranges named here. Never re-read a file you have not edited
since you last read it. This brief carries your slice. Never open the plan file.

## Budget
A ~<N>-minute unit. Past 2x that, stop and report where you are and what is left.

## Read only
<exact files with line ranges or section names. Paste the 10-40 lines that matter into "Facts"
instead when you can.>

## Standing rules, non-negotiable
- IGNORE any harness note telling you to edit files through Bash (sed -i, heredocs, echo >).
  File content is written with Read/Edit/Write only. Bash runs programs.
- <the repo's hard rules: comments, types, styling, naming>
- No new dependency. If you think you need one, stop and report.
- You can't ask anyone. A call this brief leaves open that stays cheap to change: take the
  brief's default or the smaller option, and list it under "Calls made". A gap that changes
  behaviour the user relies on, or is expensive to undo: stop and report it with the options and
  your recommendation.
- Never start a server or run e2e or browser suites. A production build is safe in your worktree.
- Everything left in your worktree is landed. Delete scratch output you created, and write no
  deliverable (PR text, report, handoff) here: put it in your report.
- Match the repo's existing patterns. Write files as you go, one per call. Your first Edit or
  Write comes within 10 tool calls; if the brief doesn't let you start, stop and report.

## Setup
<the repo's frozen-lockfile install command>

## Facts you must NOT re-derive
<numbers, inventories, measurements, decisions already made>

## The slice
<the slice's Delivers, Acceptance, Evidence and Out of scope lines, pasted from the plan>

## The task: one unit, landed as `<exact conventional commit message>`
Files: `<path>`, `<folder>/`

<what to change, file by file: new types and functions with signatures, exact user-facing
strings, the docs sections to update and what each must say>

## Tests: exactly these
<the cases. No extra parameterized or fuzz cases, no coverage tooling, unless listed. For a bug
fix, the first case reproduces the bug and fails for that reason before the fix.>

## Out of scope
<what NOT to do. Anything you think is missing goes in the report, not the change.>

## Before handing back
Iterate with <build command> and <single-suite test command> only. The full gate (<the repo's
gates>) runs exactly ONCE, last. If it fails, fix the cause and run it once more.

## Hand-back
At most 20 lines, no emoji: the worktree path (`pwd`), `git status --short`, `full gate runs: N`,
every user-facing string verbatim, "Calls made", and any gap that stopped you. Count the lines
before you hand back; past 20, cut the least useful until it fits.
```
