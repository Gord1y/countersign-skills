---
version: 1.12.0
date: 2026-11-29
title: "countersign-skills 1.12.0: rules at a quarter of the size, and agents that start lean"
summary: "The always-loaded rules drop from 13,184 to 3,065 bytes and a builder's first call from 17,949 to 3,231, with the detail moved into reference files read on demand. Agents skip the global CLAUDE.md and read the repo's own. New hooks send full test runs through gate and deny a second read of an unchanged file."
type: minor
breaking: false
highlights:
  - "Always-loaded rules at 3 KB, with the detail in rules/reference read only when a step needs it"
  - "Agents skip the global CLAUDE.md, carry their standing rules and read the repo's own CLAUDE.md"
  - "Hooks send full test runs through gate and deny a second full read of an unchanged file"
tags:
  - claude-code
  - codex
  - antigravity
  - orchestrate
  - hooks
testedWith:
  claudeCode: "2.1.332"
  codex: "0.159.3"
---

## Added

- **Two deny hooks.** A full test suite run by hand is denied and sent through `gate`, in a repo
  whose CLAUDE.md has a `gate:` line under `## Gates`. A second full read of an unchanged file is
  denied.
- **Scoped gate lines.** `gate` runs only a scoped line when every changed path matches its glob.
- **Session start prints git state once**, so agents stop asking for it one by one.
- **A `copy-or-i18n` playbook** in `orchestrate` routes catalog-only changes through a narrow set
  of steps.
- **`handoff-lint`.** `context-transfer` writes a 2 KB handoff in seven capped sections, and
  `handoff-lint` checks it.

## Changed

- **Rules at 3 KB.** The always-loaded rule layer drops from 13,184 to 3,065 bytes. The detail
  moved into `rules/reference/*.md` and orchestrate's step files.
- **Agents start lean.** All six agents set `omitClaudeMd: true`, end with a `## Standing rules`
  section of at most 1,229 bytes, and read the repo's own `CLAUDE.md` or `AGENTS.md` after their
  brief. A builder's first call drops from 17,949 to 3,231 bytes. The qa agent preloads only
  `qa-tester`, which takes its first call from 39,581 to 16,877 bytes.
- **Orchestrate loads one step at a time**, asks one round of questions, writes slice-only briefs
  and spawns a planner only for a unit of 3 or more files or a new contract. An unattended run
  skips whatever the attended playbook skips.
- **Ranged reads.** Skills read the catalog and the glossary by range, and the knowledge index is
  tagged with sizes.
- **`repo-knowledge` and `retro`** dispatch their readers on Claude, per the orchestration rule.
- **The README** describes Countersign's Skills pane.

## Fixed

- **PR walls need a real walkthrough.** `pr-walkthrough` passed any body with the word
  "walkthrough". It now needs a `## Walkthrough` section with an image or a walkthrough file link,
  and refuses "no walkthrough" or "not needed".
- **`gh -R` and `--repo`.** `pr-walkthrough` and `pr-size` now recognise `pr create` after them.
- **Codex and Antigravity reference paths.** `install.sh` rewrites `reference/` pointers to absolute
  `rules/reference/` paths in the generated `AGENTS.md` and `GEMINI.md`.
- **`plan-lint`** refuses placeholder answers and a question with no `Answer:` line.
- **`land-worktree`** no longer prints a git warning when a builder adds a new folder.

## Removed

- None.

## Security

- None.

## Upgrading

- Re-run `install.sh` to link the new rules, reference files, agents and hooks.
- Open PRs with `--body-file`: a one-line inline `--body $'...'` is now refused.
