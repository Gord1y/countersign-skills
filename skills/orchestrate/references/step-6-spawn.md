# Step 6: spawn

**Under Codex** there is no `Agent` tool: this step holds the fence and the worktree rules, and you
cut the worktree by hand as `SKILL.md` "When this engages" says.

- **Check the agent types once, before the first spawn.** Read the list of agent types the Agent
  tool offers. When `builder` is on it, every unit spawns as `subagent_type: "builder"`
  (`agents/builder.md`), which carries `isolation: worktree`, and always with `model` and
  `effort`. Never cut worktrees by hand with `git worktree add`, let builders commit, or
  cherry-pick their work: that bypasses Step 8. Codex is the one exception: it has no
  `builder`, so it cuts `agent-codex-<NN>` worktrees by hand. Only when `builder` is missing (a
  skills-only install), orchestrator mode does not run: build each unit yourself, one commit each, `gate`
  before each, and note that in the plan file. Check `planner`, `reviewer` and `qa` the same way
  for Steps 3, 7 and 9. Where `planner` is missing, write the spec yourself in the main session.
- The worktree is cut from your `HEAD` only under `worktree.baseRef: "head"`, which the install
  sets; without it, worktrees start from the remote default branch. Check the worktree, not the
  settings file: right after the first spawn, `git worktree list` must show the new worktree at
  your `HEAD`. If it does not, stop that builder and park the run until the user adds the setting.
- **Fence the batch.** From the checkout that lands the work, run
  `"${CLAUDE_SKILL_DIR}/scripts/plan-lint" fence <plan> <batch slice ids>` before the spawn
  message. It limits that checkout's builders to those slices' globs
  (`references/plan-contract.md`). A fence denial in a builder's hand-back is a `parked` row, not
  a reason to widen the fence. The fence holds only worktrees named `agent-*` under
  `<landing checkout>/.claude/worktrees/`. Confirm that each spawned worktree path starts with
  `<landing checkout>/.claude/worktrees/agent-`; if it does not, the fence does not hold that
  unit, so park it.
- **Spawn with a pointer.** In a run folder the prompt is one line: "Your brief is `<absolute path
  to units/NN-<slug>.md>`. Read it first; it is the whole task." Without a folder, paste the brief.
- **At most 4 writing builders in flight**, a parallel batch in one message. A unit that touches a
  file another unit changes waits until that one is landed, so its worktree is cut from a `HEAD`
  that already has it.
- **Pilot first** with 4 or more units: spawn the first ready unit, verify its hand-back, fold what
  it got wrong into the pending briefs, then fan out. Skip it for 3 or fewer, near-identical units,
  or a resume past a clean first hand-back.
- **Watch the budget.** Each time you are re-invoked, compare each builder's elapsed time with its
  budget. Past twice the budget, stop it with `TaskStop`. A message through `SendMessage` does not
  stop a running agent. Then note why and re-brief a smaller unit.
- Research agents don't count against the cap. Only known fan-out skills nest subagents.

## Anti-patterns

- Builders sharing the main working tree, or committing in their worktrees.
- Spawning without an approved split, or without `model` and `effort`.
- Spawning a parallel batch one message at a time.
- Messaging an over-budget builder instead of stopping it.
