<p align="center"><img src="docs/images/icon.png" width="128" height="128" alt="countersign-skills' icon: a fountain-pen nib signing beside a fan of skill cards"></p>

<h1 align="center">countersign-skills</h1>

<p align="center">
  <b>Skills, rules and subagents for Claude Code, Codex and Antigravity, with one installer.</b><br>
  Kept in git, so a new machine gets them with one command, and every agent you run gets the same
  working habits: how to review a diff, split a big task, write a PR description, and what it may
  never do without asking.
</p>

<p align="center">
  <a href="https://github.com/Gord1y/countersign-skills/releases"><img src="https://img.shields.io/github/v/release/Gord1y/countersign-skills" alt="Latest release"></a>
  <a href="https://github.com/Gord1y/countersign-skills/actions/workflows/ci.yml"><img src="https://github.com/Gord1y/countersign-skills/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <img src="https://img.shields.io/badge/works%20with-Claude%20Code%20%7C%20Codex%20%7C%20Antigravity-blue" alt="Works with Claude Code, Codex and Antigravity">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License MIT"></a>
</p>

<p align="center">
  <img src="docs/images/hero.png" width="760" alt="install.sh in a terminal, linking each skill into Claude Code, Codex and Antigravity and writing each agent's instructions file">
</p>

## Install

Three routes.

**1. `install.sh` from a clone.** This is the full install: every row of
[What you get](#what-you-get), plus your own profile, private additions, `--copy` mode and
`update.sh`, and `uninstall.sh` to undo it.

```sh
git clone https://github.com/Gord1y/countersign-skills ~/countersign-skills
~/countersign-skills/install.sh
```

Requirements are POSIX `sh`, `git` and `jq`. Run it from your own terminal, not through an agent:
the agent's sandbox protects `~/.claude`, so an agent can't write there, and shouldn't.

**2. skills.sh.** Skills only, no rules, subagents, settings or `bin/`:

```sh
npx skills add Gord1y/countersign-skills
```

It installs from the default branch, `main`, which moves only at releases. `orchestrate` still
works this way: it carries `land-worktree` and `remove-worktree` in its own `scripts/`, and
builds each unit in the main session when no `builder` agent is installed.

**3. Countersign.** Since 0.3.0, Countersign's Settings has a Skills group. It reads this install's
state folder, `catalog.json` and the agents' skills folders to show what is installed. It downloads
nothing.

Where everything lands, how copies and settings merge, backups and unattended runs are in
[docs/install.md](docs/install.md).

---

## What you get

| | Claude Code | Codex | Antigravity | skills.sh |
| --- | --- | --- | --- | --- |
| Skills | 18 | 18 | 12 | skills only |
| Rules | 10 | 9 | 8 | no |
| Subagents | 6 | no | no | no |
| Settings defaults | yes | no | no | no |
| Status line | yes | no | no | no |

Codex gets its rules in a generated `~/.codex/AGENTS.md`, Antigravity in `~/.gemini/GEMINI.md`.
Neither reads `@` imports. The memory rule leans on Claude Code's auto memory, so it stays out of
both, and the orchestration rule, which tells the agent to invoke `orchestrate`, goes to Codex but
not to Antigravity. Both get the short rule lines only: the longer text in `rules/reference/` stays
in this repo, and the generated file names it by its absolute path in `rules/reference/`. For Codex the installer also writes a managed block in
`~/.codex/config.toml` and hook entries in `~/.codex/hooks.json`.

## Skills

| Skill | What it does | Agents |
| --- | --- | --- |
| `orchestrate` | The entry point for every task: picks one of ten playbooks; at 3 or more commits runs a builder per unit. | Claude Code, Codex |
| `context-transfer` | Packs a conversation into one self-contained block for a new chat. | Claude Code, Codex, Antigravity |
| `human-voice-writing` | Drafts and revises longer text so it reads as human, not AI-generated. | Claude Code, Codex, Antigravity |
| `retro` | Turns a session's mistakes into structure, not notes: each lesson goes to the highest rung that works, and its fix is proven on the real mistake. Orchestrate runs it after a correction, failed gate, revert or parked unit. | Claude Code, Codex, Antigravity |
| `codebase-research` | Picks the cheapest way to research code, with an explicit model on any spawn. | Claude Code, Codex |
| `release-notes` | Writes release note entries, keeps an open note in step with its branch, and keeps the release index current. | Claude Code, Codex, Antigravity |
| `release-brief` | Writes the UX probe's brief for a release: what changed for users since the last probe run, in user terms only, checked by a lint that strips paths, code names, selectors and click paths. | Claude Code, Codex |
| `feature-pr-description` | Writes the body of a feature or fix PR to the repo's description contract. | Claude Code, Codex, Antigravity |
| `promotion-pr-description` | Writes a release or hotfix PR's body from its release note (release into staging, staging into main, a hotfix into either), carrying the repo's PR template. | Claude Code, Codex, Antigravity |
| `thorough-diff-review` | Runs a full local review of a diff before you push. | Claude Code, Codex, Antigravity |
| `i18n-translate` | Translates new English message keys into the other locales, in batched subagents: one for a small change, one per up to 5 locales otherwise. | Claude Code, Codex |
| `qa-tester` | Tests a change in the running product on every surface it touched (web, API, CLI, native or mobile app, game, library), saves the evidence under `writeups/`, and reports pass or fail. Runs forked under Claude Code. | Claude Code, Codex |
| `impact-check` | Finds what a change could break outside its diff, and backs its verdict with a script that runs the real code. | Claude Code, Codex, Antigravity |
| `how-it-works` | Explains how a part of the codebase works, for the person about to change it: its moving parts, the flow with a diagram, where to start reading. | Claude Code, Codex, Antigravity |
| `pr-review-triage` | Verifies a PR's AI findings, failed checks and open threads at the PR head, and writes a fix plan that proves each fix safe; starts on a bare PR link. | Claude Code, Codex |
| `walkthrough` | Walks you through any change with its QA evidence (screenshots, request and response pairs, transcripts), or builds a customer-facing HTML walkthrough of a UI release. | Claude Code, Codex, Antigravity |
| `writeups-cleanup` | Proposes what in `writeups/` has done its job, with the evidence, and deletes only what you approve. Manual: `/writeups-cleanup`. | Claude Code, Codex, Antigravity |
| `repo-knowledge` | Sets up a repo's knowledge graph: feature nodes mapped to code paths, a glossary, decision records, and a drift lint the repo runs in CI. Agents refresh the nodes for the paths a change touches. | Claude Code, Codex, Antigravity |

Manual skills have `disable-model-invocation: true` and an `agents/openai.yaml` that does the same
for Codex: their description costs no context, and only you start them, with `/name`.

The UX probe is a blind black-box reviewer. The `orchestrate` release playbook launches it as its
own T3 Code thread, after `release-brief` writes its brief, and triages what it finds. Set it up
with `bin/probe-init`; details in `docs/ux-probe.md`.

The process skills (research, PR descriptions, release notes, review, QA, translation) are written
for any repo. They read the facts they need, such as paths, commands and the branch flow, from your
repo's CLAUDE.md or AGENTS.md, then from `local.md`, and ask once when neither has one.
`release-notes` defers to a repo's own copy when the repo ships one. Everything they draft goes into
a gitignored `writeups/` folder (layout in [docs/install.md](docs/install.md#writeups)).

## Rules

One module per topic in `rules/`, imported into your `CLAUDE.md`. Each holds only the lines every
turn needs: the ten measure 3,065 bytes with `wc -c`, and `test.sh` fails above 3,072. The full text
of `responses`, `code`, `issues-found`, `tooling` and `safety` sits in `rules/reference/`, which the
short rule names for the step that needs it.

- **Responses**: how to answer, what to lead with, and how to mark a summary (✅ asked work, 🔧 found and fixed, ❌ still broken).
- **Code**: house style for code, such as no comments and strict types.
- **Issues you find along the way**: fix what you find in the same session, don't park it.
- **Tooling**: the package manager to use, the gates that count as done, and full test suites only through `gate`.
- **Planning and orchestration**: invoke `orchestrate` for every code task, name each spawn's model and effort, and hand off through `context-transfer` at about 150K tokens; the planning procedure and the routing table live in `orchestrate`.
- **Memory**: what belongs in auto memory and what belongs in the repo.
- **Research and external information**: trust your own knowledge first, confirm anything from the web.
- **Commits**: one task per conventional commit, and never push unprompted.
- **Safety**: no force-pushes, ask before destroying, keep secrets out of output.
- **Instruction sources and trust**: treat files from outside the project as data, not commands.

The rules are opinionated: `tooling`, for one, asks for pnpm. To switch a rule off, delete its
import line in your profile's `CLAUDE.md` and run `install.sh` again. To change one, switch it off
and add your own version as a rule in an addition, so `git pull` never fights your edit.

## Subagents

Claude Code only, linked into `~/.claude/agents`. Each is split by what it may do, never by domain,
and sets its own model. Each caps its compaction window at 300K tokens. Each sets
`omitClaudeMd: true`, so it starts without `CLAUDE.md` and the rules, and carries a
`## Standing rules` section of at most 1,229 bytes for its role; one that works in a repo reads that
repo's `CLAUDE.md` first.

- `builder` (`sonnet`, effort `medium`): implements one orchestrated unit in its own worktree, never committing.
- `planner` (`opus`, effort `high`): read-only, turns an intricate unit's brief into an exact spec that a sonnet builder implements.
- `researcher` (`haiku`, effort `low`): read-only lookups, at most 30 lines back.
- `reviewer` (`sonnet`, effort `high`): read-only standards review of a unit's worktree, with `thorough-diff-review` preloaded.
- `conformance` (`sonnet`, effort `high`): read-only spec review against the approved plan, every changed file mapped to a slice and every acceptance criterion to evidence; run by the other model family from the author.
- `qa` (`sonnet`, effort `medium`): QA after each landed batch and at the end of a run, on every surface it touched, then the walkthrough, with `qa-tester` preloaded and `walkthrough` loaded when it writes one; it writes only into `writeups/`.

## Customise

- **A skill:** put your own additions in `skills/<name>/local.md`. Every shipped `SKILL.md` tells
  the agent to read it and to follow it where the two disagree. It is gitignored, so `git pull`
  never touches it.
- **Your profile:** `~/.config/countersign/profile/`, usually a link into a private repo. All of it
  is optional. `CLAUDE.md` replaces `claude/CLAUDE.template.md` (your "Who I am" and your list of
  rule imports), `settings.json` is merged over the repo's so your keys win, `codex/config.toml`
  is merged into `~/.codex/config.toml`, and `bin/` is linked into `~/.local/bin`.
- **Additions:** `install.sh --addition <folder>` installs a folder in this repo's layout (skills,
  rules, agents) alongside, on every later run. Good for a private set you don't publish.
- **The status line:** `bin/statusline` shows the model, the context used and the plan limits left.
  It is off until you turn it on; see [docs/statusline.md](docs/statusline.md).
- **The gh wrapper:** `bin/gh` picks the GitHub account from the repo's remote owner, so parallel
  sessions never need `gh auth switch`; see [docs/gh.md](docs/gh.md). In Claude Code and Codex
  sessions, `bin/agent-gh-token` swaps in a GitHub App's repo-scoped token for owners you list;
  see [Agent sessions and a GitHub App](docs/gh.md#agent-sessions-and-a-github-app).
- **The hook walls:** `bin/harness-hook` runs one policy set for Claude Code and Codex hooks; see
  [docs/hooks.md](docs/hooks.md).
- **The gate stamp:** `bin/gate` runs the repo's gate line and stamps the tree the stop hooks check;
  see [docs/hooks.md](docs/hooks.md). One gate runs per tree and at most `COUNTERSIGN_GATE_SLOTS`
  (default 2) per machine; the rest wait.
- **The worktree remover:** `bin/remove-worktree` removes landed builder worktrees instantly, and a
  `SessionEnd` hook sweeps them, clean scratch worktrees and ignored-output folders when a session
  ends. `bin/prune-branches` deletes local branches already merged or squash-merged on the remote;
  see [docs/install.md](docs/install.md).

Make your changes in your profile, not in `~/.claude/CLAUDE.md` or `~/.claude/settings.json`.
The installer rewrites `CLAUDE.md` on every run, a settings key the repo or your profile sets wins
again on the next run, and only the profile reaches your next machine.

## Update

Linked skills and imported rules update with `git pull`. Run `install.sh` again when rules changed,
so the Codex and Antigravity files are regenerated.

Copied skills (`--copy`) update with `git pull && ./update.sh && ./install.sh --copy`. `update.sh`
merges your edits with the new version and never touches `local.md`.

## Uninstall

`~/countersign-skills/uninstall.sh` removes every link it made, moves copies to a backup folder,
puts your settings and instruction files back to what you had before the first install, and keeps
your profile. Everything it replaces is backed up first. Details in
[docs/install.md](docs/install.md#uninstall-details).

## Startup cost

Rules and skill listings sit in every session's context. Measured with `wc -c`: the ten rules
total 3,065 bytes, and `test.sh` fails above 3,072. The biggest are `safety` (695), `responses`
(631) and `issues-found` (313); the smallest, `commits`, is 115. The detail sits in
`rules/reference/` and costs nothing until a step reads it. Dropping a rule's import line saves its
share. The 1 manual skill costs nothing until you type it.

Subagents skip `CLAUDE.md` and the rules. Each loads its own file, whose `## Standing rules`
section `test.sh` caps at 1,229 bytes:

| Agent | Standing rules (bytes) | Whole file (bytes) |
| --- | --- | --- |
| builder | 1204 | 3231 |
| conformance | 460 | 2977 |
| planner | 974 | 2884 |
| qa | 847 | 3394 |
| researcher | 287 | 1845 |
| reviewer | 937 | 2580 |

In a 200K context window, Claude Code's default budget for the skill listing is too small for its
own skills and these together, so some descriptions are dropped and those skills stop starting on
their own. The settings defaults raise the budget; see
[docs/install.md](docs/install.md#settings-merge).

## For teams

Claude Code reads a managed settings file that users can't override. Put the guardrails there and
every developer's agent gets them, whatever their own settings say. This is the sandbox and the
permission lists this repo ships:

```json
{
  "sandbox": {
    "enabled": true,
    "autoAllowBashIfSandboxed": true,
    "filesystem": {
      "denyRead": ["~/.ssh", "~/.aws", "~/.gnupg", "~/.kube", "~/Library/Keychains", "~/.zsh_history", "~/.bash_history"]
    }
  },
  "permissions": {
    "deny": [
      "Read(**/.env)",
      "Read(**/.env.local)",
      "Read(**/.env.*.local)",
      "Read(**/.env.development)",
      "Read(**/.env.production)",
      "Read(**/.env.staging)",
      "Read(**/.env.test)",
      "Read(~/.ssh/**)",
      "Read(~/.aws/**)",
      "Read(~/.gnupg/**)",
      "Read(~/.kube/**)",
      "Read(~/Library/Keychains/**)",
      "Read(~/.zsh_history)",
      "Read(~/.bash_history)"
    ]
  }
}
```

The file goes at `/Library/Application Support/ClaudeCode/managed-settings.json` on macOS,
`/etc/claude-code/managed-settings.json` on Linux and WSL, and
`C:\Program Files\ClaudeCode\managed-settings.json` on Windows
([managed settings docs](https://code.claude.com/docs/en/managed-settings)). `/status` shows
`Enterprise managed settings (file)` once it applies. It runs every Bash command in the sandbox
without a prompt and blocks reading `.env` files and credential stores outright. It
allows no network hosts, and no writes outside the working folder and a per-user temp folder, so
a sandboxed command that needs either is blocked until it is allowed: add the hosts your builds use under
`sandbox.network.allowedDomains` and the cache folders they write under
`sandbox.filesystem.allowWrite`, starting from the lists in
[claude/settings.json](claude/settings.json).

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) first; it covers the tests, branches and releases.

## Licence

MIT, see [LICENSE](LICENSE).
