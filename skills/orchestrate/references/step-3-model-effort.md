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
  Never route a builder, planner or reviewer there.
- **Never omit `model` or `effort`**: an unnamed spawn inherits the main session's tier and
  effort. The `Agent` tool's `effort` beats the agent's frontmatter, so pass both even to agents
  that pin them.

The main session plans. Never delegate the split, unless the user says the task is low priority.

## Routing

Every Agent spawn names `model` and `effort`: `haiku` with `low` to search and read, `sonnet`
with `medium` to build and QA and `high` to review, `opus` with `high` for the planner, or
anything else only with the reason in the prompt.

Under T3 Code, Codex does one job: the conformance review of Claude-written code, through
`delegate_task`, so every review comes from the other model family. Everything else runs on
Claude, mechanical builds and translators included. A `delegate_task` brief points at the role's
`agents/<role>.md` and says "start with a fresh context". Route by the table below.

| Work | Under T3 | Outside T3, or on fallback |
| --- | --- | --- |
| Translators for `i18n-translate`: one under 20 strings, else one per up to 5 locales | `haiku`, `low` | `haiku`, `low` |
| A mechanical build unit (the brief names every change) | `builder`, `sonnet`, `medium` | `builder`, `sonnet`, `medium` |
| Conformance review of Claude-written code | `delegate_task` to `codex`, `gpt-6-sol`, `reasoningEffort: high`, `agents/conformance.md` as the role | `conformance`, `sonnet`, `high`; the report says the review was same-family |
| Conformance review of Codex-written code | `delegate_task` to `claudeAgent`, `claude-sonnet-5-5`, `effort: high`, `agents/conformance.md` as the role | From Claude: `conformance`, `sonnet`, `high`. From Codex: the user runs it in Claude Code |
| Everything else: research, judgement builds, standards review, QA, planning | Claude, as above | Claude, as above |

When Codex's quota or model is unavailable, the review of Claude-written code runs on Claude and
the report says it was same-family. Outside T3, where Codex can't be reached, the review of
Codex-written code waits for the user to run it in Claude Code, and the report names it as an
action for the user.

## Run folder, for series of 4 or more

Runs of 4 or more units keep their state in a folder outside the repo, so a compaction or a
resume costs one small file read. Read `references/run-folder.md` before the first spawn of such a
run. Shorter runs live in context and need no folder. Phased work keeps one run folder per phase
under an index plan, described in the same file.

## Anti-patterns

- Writing the code yourself because it is faster.
- Deciding a load-bearing question quietly, or asking mid-run.
- An opus builder: plan on opus, build on sonnet.
