# Step 3: decisions first, then the model and effort

**Under Codex** there is no `Agent` tool, so you build each unit yourself in its own worktree, as
`SKILL.md` "When this engages" says.

**You never touch repo source**: no `src/`, no tests, no config the builders own. Briefs, plans,
run state, commit messages and integration fixes are yours. A one-line fix found mid-run is still a
builder's job: fold it into a pending brief or queue it as a unit. The exception is a failure the
integration itself creates (an overlap you port by hand, a hook failure on your commit).

**An open decision is a question for the user, not a model tier.** If you catch yourself writing
"figure out the best way to" in a brief, the brief is not finished and you owe a question.

- **`sonnet` with effort `medium`, the default,** when the brief names the exact changes: files,
  shapes, decisions.
- **A planner first** only when the unit touches 3 or more files or adds or changes a contract (a
  public API or type, a schema, a migration, a hook payload, a CLI flag), and the implementation is
  intricate: a cross-cutting refactor, a subtle concurrency or cache interaction, anything where a
  plausible wrong answer still compiles and passes. Otherwise the builder works from the brief. The
  planner reads the unit file and the code by range, never the plan file. Spawn `planner` with
  `model: "opus"` and `effort: "high"`, pointing at the unit file. Then spawn the builder on
  `sonnet` with `medium`, or `high` for the hardest units, from the brief plus the spec. Builders
  never run on opus. Questions the planner writes become `parked` rows in the
  decision log, and only that unit parks. The one-line reason for the planner goes into the split
  and the unit table. Not "edge-case heavy": list the cases (Step 5) and skip the planner.
- **`haiku`** only where a known fan-out skill pins it, such as one translator per locale.
  Never route a builder, planner, reviewer or researcher there.
- **Never omit `model` or `effort`**: an unnamed spawn inherits the main session's tier and
  effort. The `Agent` tool's `effort` beats the agent's frontmatter, so pass both even to agents
  that pin them.

The main session plans. Never delegate the split, unless the user says the task is low priority.

## Run folder, for series of 4 or more

Runs of 4 or more units keep their state in a folder outside the repo, so a compaction or a
resume costs one small file read. Read `references/run-folder.md` before the first spawn of such a
run. Shorter runs live in context and need no folder. Phased work keeps one run folder per phase
under an index plan, described in the same file.

## Anti-patterns

- Writing the code yourself because it is faster.
- Deciding a load-bearing question quietly, or asking mid-run.
- An opus builder: plan on opus, build on sonnet.
