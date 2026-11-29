# Installer internals

The README covers the install routes and the common options. This page holds the detail behind
`install.sh`, `update.sh` and `uninstall.sh`: what gets linked or copied, where it goes, how the
settings merge, and what to expect when a run is unattended.

## Where skills go

`install.sh` links every skill into the skill folder of each installed agent that supports it:

| Agent | Folder |
| --- | --- |
| Claude Code | `~/.claude/skills` (or `$CLAUDE_CONFIG_DIR/skills`) |
| Codex | `~/.agents/skills`, when `~/.codex` exists |
| Antigravity CLI | `~/.gemini/antigravity-cli/skills`, when that folder exists |

It also links every file in `agents/` into `~/.claude/agents` (or `$CLAUDE_CONFIG_DIR/agents`), in
both modes. Every agent sets `omitClaudeMd: true`: it starts without `CLAUDE.md` and the rules and
carries its own `## Standing rules` section instead, and one that works in a repo reads that repo's
`CLAUDE.md` or `AGENTS.md` first.

A folder already at a skill's place is moved to `~/.config/countersign/skills/backups/<time>/`
first, never deleted; the newest 5 runs' backups are kept. A link to a skill this repo no longer has
is removed. Running it again changes nothing.
`--skills orchestrate,human-voice-writing` installs only the skills you name.

A manual skill ships `agents/openai.yaml`, which turns off implicit invocation in Codex. It
travels inside the skill folder, so links and copies carry it with no extra step.

## Link or copy

Plain `install.sh` links, so an edit is a git commit and `git pull` updates the skill.

`--copy` copies each skill instead, for when you want to edit skills in place. It records every
copied file's version and checksum in `~/.config/countersign/skills/manifest.tsv` and keeps the
shipped version in `~/.config/countersign/skills/base/<agent>/<skill>/`, so later updates can be
merged with your edits. A second `--copy` run leaves the copies it made alone. Running without
`--copy` turns a copy back into a link, after moving the copy to the backup folder.

## Global instructions

`install.sh` writes `~/.claude/CLAUDE.md` from your profile's `CLAUDE.md`, else from
`claude/CLAUDE.template.md`, with this repo's path filled in for `{ROOT}`. An existing file that
differs is moved to the backup folder first. Claude Code reads the imported rule files as if they
were part of the file. Edit `claude/CLAUDE.template.md`, never `~/.claude/CLAUDE.md`, so the change
reaches every machine.

Codex and Antigravity don't read `@` imports, so `install.sh` also generates their global
instructions from your `~/.claude/CLAUDE.md`, with every import expanded and only the rules
`rules.tsv` marks for that agent (the orchestration rule needs `orchestrate`, which Antigravity
does not get):

| Agent | File | When |
| --- | --- | --- |
| Codex | `~/.codex/AGENTS.md` | `~/.codex` exists |
| Antigravity | `~/.gemini/GEMINI.md` | `~/.gemini/antigravity-cli` exists |

Both are generated files: edit `claude/CLAUDE.template.md` or the rules, then run `install.sh`
again. A file that differs from what it would write is moved to the backup folder first.

The rules hold only the lines every turn needs. The longer text of `responses`, `code`,
`issues-found`, `tooling` and `safety` sits in `rules/reference/`, named by a path relative to
`rules/`. Claude Code resolves it from the imported file's path. Codex and Antigravity get the
short lines and no copy of the longer text; their generated file names it by its absolute path in
this repo's `rules/reference/`.

## Profile, additions and state

Everything personal stays out of this repo, in `~/.config/countersign/` (under `$XDG_CONFIG_HOME`
when that is set, as Countersign does):

- **`profile/`**, your layer, usually a link into a private repo. Every part is optional:
  - `CLAUDE.md`: "Who I am" and the list of rule imports, used instead of
    `claude/CLAUDE.template.md`. Drop an import line to switch that rule off.
  - `settings.json`: merged over `claude/settings.json`, so your keys win, and the permission,
    sandbox and auto-mode lists add up (see [Settings merge](#settings-merge)).
  - `bin/`: linked into `~/.local/bin` next to this repo's `bin/`.
  - `codex/config.toml`: your Codex settings, merged into `~/.codex/config.toml` (see
    [Codex settings](#codex-settings)).
  - `worktree-only.tsv`: the repos whose main checkout the write fence refuses to edit, one
    absolute path per line (`~/` allowed, blank lines and `#` lines skipped). Work on a listed repo
    happens in a worktree under `.claude/worktrees/`. See [Hook walls](hooks.md#write).
- **Additions**: `install.sh --addition <folder>` records a folder in this repo's layout
  (`skills.tsv` and `skills/`, `rules.tsv` and `rules/`, `agents/`) and installs it alongside on
  every later run: its skills and agents are linked, and its rules are imported into `CLAUDE.md`
  for the agents its `rules.tsv` names. A name that two sources both install stops the run.
- **`skills/`**, the installer's state: the copies' manifest and base versions, the backups, the
  list of additions (`additions.tsv`), `settings-layer.json` (the exact settings the last run
  merged), `sources.tsv` (the folders the last run installed from), and `originals/` (your files
  from before the first install, for `uninstall.sh`).
- A link that points into a folder in `sources.tsv` counts as the installer's own. So after this
  repo or an addition moves or is dropped, the next `install.sh` removes the links left dangling
  into the old place, and `uninstall.sh` removes them too. Until that run every skill, agent and
  rule from the moved folder is missing, so run `install.sh` from the new place right after a
  move.

## Settings merge

`install.sh` merges `claude/settings.json`, then your profile's `settings.json`, into
`~/.claude/settings.json` (it needs `jq`):

- Every key the repo file sets wins, and a key your profile sets wins over the repo's. An array
  outside the lists below is replaced whole.
- Keys neither sets stay as they are: hooks another tool installed (Countersign's), and anything
  Claude Code writes for this machine.
- These lists are joined, not replaced, so an entry from any layer survives:
  `permissions.allow`, `ask` and `deny`; the sandbox's `excludedCommands`,
  `filesystem.allowRead`, `denyRead`, `allowWrite` and `denyWrite`, and
  `network.allowedDomains`; `autoMode.environment` and `allow`; and `hooks.SessionStart`,
  `SessionEnd`, `PreToolUse`, `Stop` and `SubagentStop` (see [docs/hooks.md](hooks.md)). So rules
  Claude Code saved from a "don't ask again" answer survive, a hook you added stays next to the
  repo's, and a profile adds to a list without hiding the repo's entries. No layer can take out another layer's entry: to narrow a joined list, edit the file
  that adds the entry.
- Before merging, each value the last run merged (`settings-layer.json`) comes out again, the way
  `uninstall.sh` takes it out. So a key or rule that the repo or your profile drops is removed
  on the next run, and so is a path-bound rule after the repo moves. A value you changed since,
  and one you had before the first install, stay.
- There is no `ask` list: inside the sandbox nothing prompts, and outside it the auto-mode
  classifier decides. `deny` blocks reading `.env`, `.env.local`, `.env.*.local`,
  `.env.development`, `.env.production`, `.env.staging` and `.env.test` at any depth, for the
  Read tool and sandboxed commands alike.
  `.env.example` and other templates stay readable and editable. The files are named because a
  deny always beats an allow: `Read(.env.*)` would also hide `.env.example`, and no `allowRead`
  re-opens it for the Read tool. Each rule starts with `**/` because a relative rule such as
  `Read(.env)` reaches sandboxed commands only at the top of the working folder, so a nested or
  worktree `.env` stayed readable.
- `deny` and `sandbox.filesystem.denyRead` both list the credential stores: `~/.ssh`, `~/.aws`,
  `~/.gnupg`, `~/.kube`, `~/Library/Keychains` and the shell histories. Each covers what the other
  misses: a `denyRead` entry doesn't stop the Read tool, and a `Read(...)` deny doesn't stop a
  script that opens the file itself. Every remote these repos use is https, so git needs none of
  them. `~/.npmrc` and `~/.netrc` stay readable, because pnpm and curl read them.
- `skillListingBudgetFraction` is `0.02`: the skill listing (each model-invocable skill's name
  and description) may use 2% of the context window instead of the default 1%. In a 200K window,
  1% holds Claude Code's built-in skills and only some of these: measured with Opus 5.5 in Claude
  Code 2.1.278, 7 of the 12 lost their descriptions, and a skill without one never starts on its
  own. At 2% all 12 keep them, for about 0.6K more tokens. In a 1M window 1% is already enough, so
  the setting changes nothing there. Claude Code doesn't document it yet; it drops the descriptions
  of the least-used skills first.
- `sandbox.filesystem.allowWrite` lists the cache folders sandboxed builds write: pnpm's
  `~/Library/pnpm`, `~/.npm`, `~/.cache`, `~/Library/Caches`, Xcode's
  `~/Library/Developer/Xcode/DerivedData` and Godot's `~/Library/Application Support/Godot`. On
  macOS the per-user temp folder (`getconf DARWIN_USER_TEMP_DIR`) is added to them, because Apple's
  `git` and `xcrun` write caches there.
- `permissions.allow` gets `Read(/<folder>/**)` for `~/.claude/skills` and for each source's
  `skills/`, under its path as given and its real path. So a skill reading its own reference
  files never prompts, in any project. Both sides are needed: Claude Code applies an allow rule
  to a read through a link only when the rule covers the link's path and the file it resolves to.
  These are `Read` rules on purpose: `permissions.additionalDirectories` would also allow edits,
  so any session could change the installed skills without asking. A `cd` into a skill folder
  from Bash can still prompt.
- A `SessionStart` hook runs `~/.local/bin/session-state` (linked from `bin/session-state`) and
  prints the repo's git state once, about 300 bytes, so a new session or a handoff does not re-derive
  it. On `compact` and `clear` it also clears the session's re-read state. It prints nothing outside
  a git repository and fails open without the link. Claude only: Codex keeps its hooks and gets no
  `SessionStart` entry. See [session-state](hooks.md#session-state).
- A `SessionEnd` hook removes empty `.claude/.cc-writes` folders below the project folder, and a
  `.claude/` folder they leave empty. Claude Code creates one wherever a session's shell worked, so
  they pile up in subfolders. It never touches the one at the project's top, which a parallel
  session may be using, and it skips `node_modules` and `.git`. `rmdir` removes only empty
  folders, so a folder that holds anything stays. It runs in parallel with every other
  `SessionEnd` hook and can't block one. Its `timeout` is 5 seconds because the highest hook
  `timeout` sets how long Claude Code waits at exit, `/clear` and `/resume`. A cleanup cut short
  loses nothing: the next session finishes it.
- A second `SessionEnd` hook runs `remove-worktree --landed` in the project folder, so builder
  worktrees whose work is committed go when the session ends, whichever session cut them. So do
  clean detached worktrees and folders of ignored output under `.claude/worktrees/`. It does
  nothing outside a git repository or without `~/.local/bin/remove-worktree`, and prints nothing,
  so it adds no context. It keeps what `remove-worktree` keeps: a locked worktree whose builder
  may still run in a parallel session, any change no checkout has committed, and any folder with
  a process running in it. Its `timeout` is 30 seconds; a sweep cut short loses nothing, since
  the folders already renamed into the trash are deleted by the next run.
- A Claude Code session under a host such as T3 Code lives for hours and is killed, so `SessionEnd`
  rarely fires there. The same sweep therefore also starts from `bin/harness-hook` on every
  `Stop` of a session (not of a subagent), for Claude and for Codex, which has no session-end
  hook. It needs no new hook entry, so a Codex install asks for no new trust. See [the stop
  sweep](hooks.md#the-stop-sweep).

The previous file goes to the backup folder first, and an unchanged file prints `ok`. Change
settings in your profile's `settings.json` (or in `claude/settings.json`, for everyone), not in
`~/.claude/settings.json`, so the change reaches your next machine. `--no-settings` skips this
step. Personal choices (model, theme, plugins, the auto-mode entries naming your organizations) go
in your profile's `settings.json`, not here.

The sandbox protects `~/.claude` from sandboxed commands, so run `install.sh` from your own
terminal, not through an agent.

## Codex settings

When `~/.codex` exists, `install.sh` also writes two Codex files. `--no-settings` skips both, and
`CODEX_HOME` is not honoured, like the rest of the installer.

- `~/.codex/config.toml` gets a block of three top-level keys at the very top of the file, between
  the lines `# BEGIN countersign-skills: install.sh manages this block` and
  `# END countersign-skills`: `model_auto_compact_token_limit = 200000`,
  `approval_policy = "never"` and `sandbox_mode = "workspace-write"`. A re-run replaces the block
  in place: once the `# END` line exists, every line between the two markers goes, comments and
  lines of your own included, so an edit inside the block does not survive. Without the `# END`
  line only the block's keys go. Tables below it are never touched. TOML forbids
  a key twice, so a top-level line of your own for one of those three keys moves out of the file
  into `~/.config/countersign/skills/codex-config-displaced.toml`, and `uninstall.sh` puts it back.
  A multi-line value moves whole. When you add the same key at the top level again while the
  displaced file still holds it, the installer drops the new line and keeps the earlier one.
  A key written with a quoted name is not detected and Codex then rejects the duplicate. When the
  file has a table named like one of the keys (`[approval_policy.granular]`), the installer
  skips the file and prints `skipped`. It skips too when a key of those three stays above the
  first table after the block is placed, for example an indented one, and tells you to set the
  three keys yourself. Only column-0 keys above the first table (an indented `[table]` counts)
  are replaced, and a `[` line inside a multi-line array is not taken for a table.
- `uninstall.sh` puts displaced keys back at the top of the file, not on their original line, and
  normalises the final newline. A CRLF file comes out with mixed line endings, which TOML accepts.
  TOML reads top-level keys the same in any order, so the restored file means what yours did. It
  is byte for byte the same only when the displaced keys already sat first, in that order, and the
  file ended in a newline: `install.sh` adds a missing final newline and `uninstall.sh` does not
  take it out again. Table keys the profile changed always go back to their own line. When you
  deleted the block yourself, the displaced values stay in `codex-config-displaced.toml` and are
  copied to the backup folder.
- A `hooks.json` that is not an object of event arrays (a JSONC comment, a top-level `[]`) is
  left alone and printed as `skipped ... (not valid JSON)`. A 0-byte file counts as `{}`.
- The limit is one value for every Codex session, because Codex takes it from the top level and
  T3 Code's `delegate_task` passes no profile. 200000 tokens is 40% of the 500000 window of the
  gpt-6.1 models. Codex caps the limit at 90% of the model's window, so on a 272000 window it
  compacts at 200000 too, later than 40% there.
- `~/.codex/hooks.json` gets the entries of `codex/hooks.json` (`PreToolUse` for `Bash` and
  `apply_patch`, `Stop`, `SubagentStop`), each running `bin/harness-hook codex` and failing open
  without it. They are appended after the entries already there, so the keys Codex stores trust
  under (event, group index, handler index) keep their positions for entries another tool wrote,
  such as Countersign's. The merge finds its own entries by their exact command, and the last
  merged file is recorded in `codex-hooks-layer.json` so a run removes entries the repo dropped.
  Changing one of our entries moves it to the end of its event once, which shifts the key of an
  entry that another tool appended after ours.
- Codex skips an unmanaged hook until you trust it. After the first write the installer prints a
  `trust` line: start `codex` and pick "Review hooks" or "Trust all and continue". The installer
  never writes `trusted_hash`. A tool that rewrites `hooks.json` may drop our entries until the
  next `install.sh` run.
- On every run the installer also lists each hook key `hooks.json` declares that has no
  `trusted_hash` in `config.toml`, for `~/.codex` and for each T3 Code shadow home
  (`~/.t3/userdata/providers/codex/<instance>/shadow`) whose `hooks.json` links to
  `~/.codex/hooks.json`. Each home gets one `trust` line with a `CODEX_HOME=<home> codex` command.
  T3 Code runs Codex from the shadow home, and Codex keys trust by the path it opened, so the
  entries for `~/.codex/hooks.json` do not cover the shadow home. The installer cannot see a stale
  hash for a changed hook, which the `trust` line after a write covers. It never writes
  `trusted_hash`.
- `~/.codex/config.toml` also takes your profile's `codex/config.toml`, so a Codex choice such as
  turning plugins off follows you to every device. The fragment is a TOML subset: comments, blank
  lines, `[table]` headers (dotted, with quoted segments such as `[plugins."x@y"]`) and
  single-line `key = value` pairs with bare keys. A value is a string, a number, a boolean, a date
  or time, or an array or inline table written on one line, followed by nothing but a comment;
  an array is checked item by item (comma separated, a trailing comma allowed, no empty item) and
  an inline table pair by pair (`key = value`, bare, quoted or dotted keys, no trailing comma), each
  value recursively. A date or time needs a month of 01 to 12, a day that exists in that month (leap years
  included), an hour of 00 to
  23, a minute of 00 to 59, a second of 00 to 60 and an offset hour of 00 to 23. Arrays of tables,
  dotted keys, multi-line values and any other line stop `install.sh` before it changes anything,
  with the fragment's path and the line number on stderr. `--no-settings` skips the check.
  - The keys above the first table join the managed block after the three built-in ones. They are
    displaced and restored like those three. A profile key equal to a built-in key replaces that
    line, so the block never holds a key twice. A line of yours that the block displaced comes
    back into the file, right below the block, on the next `install.sh` run after the profile
    drops that key.
  - Each key under a table is upserted in place. TOML forbids a repeated table header, so the
    managed block cannot carry them. An existing key is replaced where it stands, and when its
    value spans several lines, all of those lines are replaced and recorded. A key the
    table lacks is inserted right after the table's header. A table the file lacks is appended at
    the end, after a blank line when the file does not already end in one.
  - Tables are matched by header, ignoring spaces around dots, quotes around a segment that
    needs none (`[plugins."a"]` is `[plugins.a]`) and the quote style (`'a@b'` is `"a@b"`). Only
    the `\\` and `\"` escapes of a quoted segment are decoded. A table that `config.toml` spells with dotted
    keys under its parent (`"x@y".enabled = true` below `[plugins]`) is not detected, and the
    appended table then makes the file invalid.
  - Before the first change, `codex-config-upserts.tsv` in the state folder records for each key
    the table, the key, whether the table was added (`kept`, `added`, or `added-spaced` when a
    separating blank line came with it) and the original lines, empty when there was none, with
    `\` written as `\\` and a line break as `\n`. A key added to a table an earlier run added
    inherits that table's `added` state. Each
    run reconciles against that record instead of starting over, so Codex's own additions, such
    as `[hooks.state."..."]` tables, stay where they are and an unchanged fragment leaves the file
    byte for byte unchanged (`ok`). A key dropped from the fragment gets its original line back,
    or is deleted when the install had inserted it. A table the install added goes too once it
    holds nothing else.
  - A value you or Codex change by hand under a key the fragment sets is overwritten on the next
    run, like a settings key the profile sets. The record keeps the original line, not that
    value, so `uninstall.sh` puts back what was there before the first install.

The previous files go to the backup folder under `codex/`, and an unchanged file prints `ok`.

## Updating copies

Linked skills and imported rules update with `git pull`. Run `install.sh` again afterwards when
rules changed, so the Codex and Antigravity files are regenerated.

Copied skills update with `git pull && ./update.sh && ./install.sh --copy`. For each file,
`update.sh` replaces it if you never edited it, keeps it if only you changed it, and otherwise
merges your edits with the new version using `git merge-file`. Your version is kept next to a
merged file as `<file>.mine`, and a merge that conflicts leaves conflict markers for you to
resolve (`update.sh` then exits 1). It prints one line per skill, for example
`merged  claude orchestrate 1.0.0 -> 1.1.0`. `local.md` is never touched. The last command
regenerates the Codex and Antigravity files and installs any skill added since.

## Uninstall details

`uninstall.sh` undoes `install.sh` for this repo, its additions and your profile's `bin/`:

- Every link it made goes: skills, agents and `bin/`. Links it didn't make stay.
- Copies move to the backup folder.
- In `~/.claude/settings.json`, each value the last install merged (`settings-layer.json`) is put
  back to what you had before the first install, or removed if you had nothing there. A value you
  changed since is kept, and so is everything Claude Code wrote. When the install created the file
  and nothing is left in it, the file goes.
- In `~/.codex`, the block at the top of `config.toml` goes and the lines it displaced come back,
  and the hook entries this repo added go from `hooks.json`. The table keys your profile's
  `codex/config.toml` upserted go back to their recorded original lines, and inserted keys and
  added tables are deleted. Each file goes too when nothing else is left in it.
- `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md` and `~/.gemini/GEMINI.md` go back to the versions you
  had before the first install (`install.sh` keeps them in `originals/`), or move to the backup
  folder if there were none.

Everything it replaces goes to the backup folder first. Your profile and the list of additions
stay, so `install.sh` puts it all back.

## Unattended runs

The aim: approve one plan, then subagents finish the work with no permission prompts and no
questions.

- **Questions are settled before the run.**
  - The `orchestrate` skill puts every load-bearing decision to you up front, at most four at a
    time.
  - A builder (`agents/builder.md`) can't ask. It takes the stated default for a reversible call,
    and logs it.
- **Prompts go away through two Claude Code features,** both turned on by `claude/settings.json`:
  - **The Bash sandbox, in auto-allow mode.** Every Bash command, in the main session and in every
    subagent, runs under macOS Seatbelt. It writes only to the working folder, the temp folders and
    the listed caches, and reaches only the listed hosts. Inside that boundary it needs no
    approval. `gh`, `docker`, `remove-worktree` and `prune-branches` run outside it and are approved as usual, but only as a command
    of their own: a line that pipes or chains one with anything else runs sandboxed as a whole.
    There `gh` can't read its token from the keychain or verify TLS, so it looks logged out; the
    tooling rule has agents filter with `gh --jq` instead. A `git worktree *` entry was dropped:
    on Claude Code 2.1.278 it left `git worktree` sandboxed even as a command of its own (tested
    2026-10-04).
  - **Protected paths stay write-denied inside the sandbox:** the `.claude` settings files and
    its `hooks`, `skills`, `agents` and `commands` folders, `.mcp.json`, `.vscode` and any `.idea`
    folder. So `land-worktree` refuses a unit that changes one, for the orchestrator to port with
    Edit. From the sandbox, `git worktree add` can't check out a repo that tracks `.mcp.json` or
    `.vscode/`, or remove a worktree holding one. An `.idea` folder a dependency ships into
    `node_modules` blocks both the install and the removal. Builder worktrees still work: Claude
    Code creates them outside the sandbox. `remove-worktree` runs outside the sandbox, so the removal works. A repo
    hit by the install failure lets its exact install command out, such as
    `pnpm install --frozen-lockfile`, with an `excludedCommands` entry and a matching allow rule.
    Builders then run that command on a line of its own.
  - **Auto mode's trust entries** (`autoMode.environment` and `autoMode.allow`). They tell the
    classifier which organizations, hosts and data are yours. They also say that a subagent may
    edit, delete and run gates inside its own worktree, that the orchestrator may land, commit and
    force-remove its own builders' worktrees, and that `qa-` test data on the local stack is
    routine.
  - **Builder worktrees start from your current `HEAD`** (`worktree.baseRef: "head"`), not from
    the remote default branch, so a builder sees the commits already on the working branch.
- **Project settings and hooks never ask.** A project `ask` rule prompts for sandboxed commands
  too, and a PreToolUse hook's `ask` forces a prompt even in auto mode: the classifier can deny it
  but never approve it. So a repo's layer denies what must never happen, such as a secret path,
  and returns nothing for the rest, leaving it to the sandbox and the classifier. A hook that
  can't resolve a path stays silent rather than asking: a `$(mktemp …)` log or a `$p` in a URL is
  not an access. Dropping a repo's asks takes three more changes, because the asks did other jobs:
  - **Drop the Bash allow rules the sandbox makes redundant.** A sandboxed command already runs
    without a prompt, so an allow rule only matters once the sandbox is off, and there it approves
    the call with no review. `Bash(find *)` then lets `find -exec`, `-fls` and `-fprint` run or
    write anything, as `sort -o`, `rg --pre` and `prettier --write` do for theirs, and no deny list
    keeps up with every flag. Keep an allow only for a command in `excludedCommands`, and deny
    its forms that run another program or write outside the repo.
  - **Keep the CI bounds.** Where a workflow runs Claude with the repo's settings, nothing can
    answer a prompt, so every ask was a deny. A runner has no sandbox, so a hook that went silent
    locally still denies when `GITHUB_ACTIONS` is `true`, and a workflow's `--allowedTools` gives
    `Read`, `Grep` and `Glob` rather than `Bash(find *)`, `Bash(rg *)` or `Bash(sort *)`.
  - **Mirror the change in Codex's rules,** `.codex/rules/*.rules`: a `prompt` rule there is an ask
    by another name.
- **Writing a permission rule:** for files only `Edit(path)` and `Read(path)` are consulted.
  `Edit` also covers Write, NotebookEdit and shell redirects, and a `Write(path)` rule is silently
  ignored. Precedence is deny, then ask, then allow. Never allow an interpreter or a shell by rule
  (`python3`, `node`, `sh -c`, `pnpm exec`) or "anything not denied"; make the narrow safe action
  free instead.
- **What still stops a run:** a push to a protected branch, a force push or a branch delete
  (denied by the `push` wall in [hooks.md](hooks.md)), anything the classifier
  judges destructive or outside the trust boundary, and a Bash command that can't run in the
  sandbox. A builder that hits one reports it, and the orchestrator parks that unit and finishes
  the rest.
- **Each subagent compacts at 300K tokens.** `autoCompactWindow: 300000` sits in each
  `agents/*.md`. It must be a plain integer, since `300k` reads as 300 and is ignored. It can only
  lower the session's window. The installer never sets `CLAUDE_CODE_AUTO_COMPACT_WINDOW`, which
  would override every agent's value.

To adjust, use `/sandbox` or the Auto mode tab of `/permissions`, then copy the change into
`claude/settings.json`.

## Writeups

Every draft the skills write goes into one gitignored `writeups/` folder in the main checkout,
resolved from the main checkout so that a worktree cleanup never deletes it:

```
writeups/
  changes/<date>-<branch-or-run>/   pr.md, walkthrough.md or walkthrough.html, shots/, qa/
  releases/<version>/               promotion-staging.md, promotion-main.md, walkthrough.html, shots/
  briefs/<date>-<topic>.md          asks for other repos or teams
  scratch/<date>-<topic>/           anything shown to the user that no skill places; delete any time
```

A `changes/` folder can go once its PR is merged and released, a `releases/` folder once the next
release ships, and `scratch/` any time. `/writeups-cleanup` proposes exactly those, and deletes
only what you approve.

## The land-worktree helper

`skills/orchestrate/scripts/land-worktree <worktree>` copies a builder worktree's uncommitted
changes into the current checkout and stages them, for the orchestrator to commit. It copies
nothing when the worktree holds commits or when one of its files changed on the branch since the
worktree was cut. It ships inside the skill, so a skills-only install has it too.

It also records what it landed: one line per landed file, the file's blob and its path, in
`countersign-landed` inside the builder worktree's git dir. A commit hook such as `lint-staged`
often rewrites a landed file as it commits it, so the exact content the builder wrote never reaches
a commit. The record is how `remove-worktree` still knows that work landed. It lives in the git
dir, not the worktree, so it is never landed itself, and `git worktree prune` deletes it with the
worktree. A record that can't be written only warns: the landing itself still counts.

`land-worktree --ported <worktree>` is for a unit that was ported by hand because a file changed on
the branch since the worktree was cut. Run it after committing the port. It copies and stages
nothing. For every regular file the worktree changed, it checks that this checkout has no
uncommitted change to it and that a commit since the worktree's `HEAD` touched it, then writes the
same record and prints `recorded  <path>` per file. Otherwise it records nothing and names each file
as `not committed here since <base>: <path>`.

## The remove-worktree command

`bin/remove-worktree <worktree>...` (or `--landed` for every builder worktree, the ones under
`.claude/worktrees/agent-*` of the main checkout and of every linked worktree, so a builder cut
inside a feature worktree counts, and `--dry-run` to only report) removes builder worktrees whose work is
already committed. It judges each worktree against every checkout of the repository that is not a
builder's: the main checkout and each linked worktree, whatever branch each has out. So work
landed on a feature branch checked out in a linked worktree counts, from wherever the command runs.
A worktree is landed in a checkout when its `HEAD` is on that checkout's branch and every changed or
untracked file is committed there: some commit on that branch held its exact content, or
`land-worktree` recorded this exact content as landed, that checkout has no uncommitted change to
the file, and a commit since the worktree's `HEAD` touched it. A deletion counts when the file is
gone or some commit deleted it. Work landed and then edited further on the branch is still
committed, so its worktree goes. A file the builder changed again after its landing is not.

It keeps a worktree, and says why, when it is the main checkout or the one the shell stands in, is
not listed by `git worktree list`, sits outside the `.claude/worktrees/` folder of the main checkout or of a linked worktree, is locked,
has a `HEAD` on no checkout's branch, or has a file no checkout has committed. Ignored files such
as `node_modules` never block it. Before it starts, it prunes worktrees whose folder is already
gone.

`--landed` also sweeps two things that are not builders, both directly under
`.claude/worktrees/`. A scratch worktree is detached, unlocked, has no uncommitted change and no
untracked file that is not ignored, and has a `HEAD` on some local branch. Hand-made QA and
profiling worktrees are of this kind. An orphan folder is not a worktree, has no `.git` entry, and
holds only entries the main checkout ignores, such as the `.next` cache a dev server wrote back
after its worktree was removed. A scratch worktree with changes is kept as `it has uncommitted
changes`, one on no branch as `its HEAD <sha> is on no branch`, and an orphan folder as `holds
<entry>, which the repository does not ignore`. A file named like a directory the main checkout
ignores does not count as ignored. A scratch worktree in the middle of a rebase or bisect is
kept, and so is an empty orphan folder younger than 10 minutes, which a parallel session may be
filling. A non-builder worktree on a branch, such as one a session entered to work on a feature,
stays untouched even when clean. Naming a scratch worktree or an orphan folder applies the same
rules.

For a scratch worktree or an orphan folder it also asks `lsof -a -d cwd` once whether any process
has its current directory inside, which a dev server serving a QA build does. Such a folder is
kept as `process <pid> runs in it`. When `lsof` is missing or fails, it is kept as `cannot check
for running processes`. `lsof` sees only the user's own processes. Builders skip this check,
since their lock covers them.

It removes by renaming the folder into `<git dir>/worktree-trash/`, running `git worktree prune`,
deleting the `worktree-agent-*` branch, and deleting the renamed files in the background. The
branch goes with `git branch -D` only when its tip is on the branch the worktree was judged landed
in; `git branch -d` would refuse every branch landed anywhere but the main checkout's branch, and
those branches piled up. The sandbox can't delete write-protected paths inside a worktree, such as an `.idea`
folder a dependency ships into `node_modules`, and `git worktree remove` unlinks every
`node_modules` file in the foreground, which is slow. The command runs outside the sandbox through
`sandbox.excludedCommands`. That is safe because it only removes committed work. A skills-only
install has the script in the orchestrate skill's `scripts/`, where it runs inside the sandbox.

## The prune-branches command

`bin/prune-branches` (with `--dry-run` to only report, `--remote <name>` for a remote other than
`origin`) deletes local branches whose changes are already on a branch of the remote. Git counts a
branch as merged only when its tip is an ancestor of the target, and a squash merge writes a new
commit with other ancestry, so `git branch -d` refuses every squash-merged branch. A branch counts
as landed on a remote branch when one of these holds, checked against the remote's default branch
first:

- its tip is an ancestor of that branch (a merge or a fast-forward);
- a squash of it is already there: a commit with the branch's tree on its merge-base has the same
  patch as one on that branch (`git cherry`, as `git-delete-squashed` does);
- every file it changed since the merge-base has the same content there.

It never deletes `main`, `master`, `staging`, the remote's default branch, a branch checked out in
any worktree, or a branch nothing was committed on yet. It never judges a branch against its own
remote copy or its upstream, so a pushed branch with an open pull request stays. It prints
`deleted <branch>: <how>` or `kept <branch>: <why>` per branch. Like `remove-worktree`, it exits
before deleting anything when it runs inside the sandbox.

## The probe-init command

`bin/probe-init <folder> --deny <path>... [--deny-tool <rule>]...` sets up the UX probe's folder.
It writes `.claude/settings.json` with `Read` and `Edit` denies for each `--deny` path and four
defaults (`~/.t3/worktrees`, `~/.claude/projects`, `~/.claude/plans`, `~/.codex/sessions`), denies
`Bash`, web access and the T3 thread and task tools, and turns on the sandbox with the same paths in
`denyRead`. It regenerates that file on every run. It refuses a folder inside a git work tree, a
folder that equals, contains or sits inside a denied path, a `..` segment and pattern characters.
It never overwrites `CLAUDE.md`, `journal.md`, `candidates.md`, `verdicts.md` or `accounts.md`,
which hold the probe's history. Details in `docs/ux-probe.md`.

## Setting up a new machine

The whole setup is this repo, a private profile repo in the same layout, and the few secrets no
repo may hold:

1. **This repo:** `git clone https://github.com/Gord1y/countersign-skills ~/countersign-skills`.
2. **Your profile repo:** clone it and link its `profile/` as `~/.config/countersign/profile`. If
   it also keeps Claude Code's memory, clone your projects and link each project's memory folder
   back into it.
3. **Install:** run `~/countersign-skills/install.sh --addition <profile repo>` from your own
   terminal. It installs the skills, the agents, `CLAUDE.md`, the settings and the profile's
   `bin/`, and installs the profile repo's own skills and rules on every later run.
4. **Secrets:**
   - The research rule looks up library docs through the context7 MCP server. Add it with your
     key, as a user-scope server:
     `claude mcp add-json context7 '{"command":"npx","args":["-y","@upstash/context7-mcp"],"env":{"CONTEXT7_API_KEY":"<key>"}}' -s user`.
   - Anything your profile's tools read, such as an MCP catalog with keys, set up by hand.
5. **Countersign:** install it. It adds its own hooks to `~/.claude/settings.json`, and
   `install.sh` keeps them.
