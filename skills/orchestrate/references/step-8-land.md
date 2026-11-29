# Step 8: land, commit, then gate once

Per unit, from the top of the checkout that has the working branch out (the main checkout, or the
worktree this session works in), with `land-worktree` from this skill's `scripts/` folder:

```bash
cd <the working branch checkout's top folder>
"${CLAUDE_SKILL_DIR}/scripts/plan-lint" verify <plan>   # exit 0 only while the approval holds
"${CLAUDE_SKILL_DIR}/scripts/land-worktree" --files <brief> <worktree>   # copies and stages them
git commit -m "<the unit's commit message>"
remove-worktree <worktree>
```

Run every landing from that checkout, and `remove-worktree` by its bare name as a Bash call of its
own, with no `cd`, `;`, `&&`, pipe or redirect: called by a path or chained, it runs inside the
sandbox, which cannot delete `.git/worktrees` records, and it stops with `nothing removed`. `land-worktree` records what it landed, so a commit hook
that reformats the files does not keep the worktree alive. `remove-worktree` runs outside the
sandbox, refuses a worktree whose changes no checkout of the repo has committed, a locked one and
one outside `.claude/worktrees/`, and removes the rest instantly (renamed into the repo's trash,
pruned, its `worktree-agent-*` branch deleted, the files deleted in the background). When it
prints `kept`, leave that worktree for Step 10 and never force it. On a
skills-only install with no `remove-worktree` on PATH, run the skill's `scripts/remove-worktree`,
which runs inside the sandbox and can fail on write-protected paths.

`land-worktree` copies nothing and exits 1 when:

- **a file changed on this branch since the worktree was cut**: the unit overlapped a landed one.
  Port its diff by hand with Edit (integration work), or respawn it on the new `HEAD`. After
  committing a hand-port, run `"${CLAUDE_SKILL_DIR}/scripts/land-worktree" --ported <worktree>`,
  which records the landing, then `remove-worktree <worktree>` as usual.
- **a file is outside the brief's `Files:` list**: unplanned work. Never widen the list to land
  it. Park the unit. When the slice's globs already cover the file, correct the brief, log a
  `deviation` row and land again.
- **the worktree is not on this branch**: the builder committed. Port the diff by hand.
- **a file is uncommitted in this checkout**: commit or set aside your own edits first; never
  discard the user's.
- **a file is on a path the sandbox write-protects**: the `.claude` settings files, `.claude/hooks/`,
  `skills/`, `agents/` or `commands/`, `.mcp.json`, `.vscode/` or `.idea/`. Port each with Edit,
  which asks the user, then run `land-worktree` again: it skips and stages files that already
  match.

The commit runs the repo's hooks in the main checkout. If a hook fails, fix the cause and commit
again; never `--no-verify`. Remove a worktree only after its commit exists, and never one whose
landing failed: it is the only copy.

**QA every landed batch that touches a surface**, with or without a dev server, before the next
batch spawns. Spawn `qa` with `model: "sonnet"` and `effort: "medium"`, scoped to that batch: its
units, the surfaces they touched, their cases, and `writeups/changes/<date>-<run>/qa/<NN>-batch/`
as the evidence folder, with no walkthrough. Unit tests mock the network, so a backend limit or an
error only the running app raises passes every gate; when a dev server serves this checkout, an
unchecked batch is already in front of the user. A FAIL becomes a fix unit before the next batch.
A case that needs a server nobody runs is BLOCKED, never passed. A batch no surface can observe
(docs, CI, a refactor with no behaviour change) skips QA, and its row says so.

Write each verdict where a compaction can't lose it: PASS, FAIL or BLOCKED per case, with the
`results.md` path, under `## QA` in each unit's file and in its row in `orchestrator.md`. Without a
run folder, put them in the plan file.

After every unit is landed, run the full gate **once** on the composed branch. Anything needing a
running app is verified by the batch checks and Step 9, never in a builder's worktree.

## Anti-patterns

- Amend loops: bundle every hand-back finding into one follow-up.
