#!/bin/sh
set -eu
unset XDG_CONFIG_HOME

root=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=lib.sh
. "$root/lib.sh"
home=$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")
copyhome=$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")
fake=$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")
updhome=$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")
trap 'rm -rf "$home" "$copyhome" "$fake" "$updhome"' EXIT

fail() {
  echo "test.sh: $1" >&2
  exit 1
}

sh -n "$root/install.sh"
sh -n "$root/update.sh"
sh -n "$root/uninstall.sh"
sh -n "$root/lib.sh"
for script in "$root"/bin/* "$root"/skills/*/scripts/* "$root"/hooks/*/*.sh; do
  [ "$(head -n 1 "$script")" = "#!/bin/sh" ] || continue
  sh -n "$script"
done

mkdir -p "$home/.codex" "$home/.claude/skills/orchestrate"
echo old >"$home/.claude/skills/orchestrate/SKILL.md"
echo '{"hooks": {"Stop": [{"hooks": [{"type": "command", "command": "mine-stop"}]}], "SessionEnd": [{"hooks": [{"type": "command", "command": "mine"}]}]}, "theme": "light", "permissions": {"allow": ["Read(//kept)"], "ask": ["Bash(kept-ask *)"]}}' >"$home/.claude/settings.json"

HOME=$home CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null

[ "$(readlink "$home/.claude/skills/orchestrate")" = "$root/skills/orchestrate" ] || fail "orchestrate is not linked for Claude Code"
printf 'policy:\n  allow_implicit_invocation: false\n' | cmp -s - "$home/.agents/skills/writeups-cleanup/agents/openai.yaml" || fail "writeups-cleanup reaches Codex without its implicit invocation turned off"
for agent in "$root"/agents/*.md; do
  name=$(basename "$agent" .md)
  [ "$(readlink "$home/.claude/agents/$name.md")" = "$agent" ] || fail "$name.md is not linked for Claude Code"
  frontmatter=$(sed -n '2,/^---$/p' "$agent")
  echo "$frontmatter" | grep -q '^model: ' || fail "agents/$name.md does not set a model"
  echo "$frontmatter" | grep -qE '^effort: (low|medium|high|xhigh|max)$' || fail "agents/$name.md does not set an effort of low, medium, high, xhigh or max"
  echo "$frontmatter" | grep -qE '^autoCompactWindow: [0-9]+$' || fail "agents/$name.md does not set autoCompactWindow as a plain integer of tokens"
  echo "$frontmatter" | grep -qx 'omitClaudeMd: true' || fail "agents/$name.md does not set omitClaudeMd: true"
  standing=$(awk '/^## Standing rules$/ { on = 1 } on && /^## / && !/^## Standing rules$/ { exit } on { print }' "$agent" | wc -c | tr -d ' ')
  [ "$standing" -gt 0 ] || fail "agents/$name.md has no ## Standing rules section"
  [ "$standing" -le 1229 ] || fail "agents/$name.md has a ## Standing rules section of $standing bytes, over 1229"
  if echo "$frontmatter" | grep -q '^skills: *[^ ]'; then
    fail "agents/$name.md lists its skills inline; write them as a YAML list so this test can check them"
  fi
  for skill in $(echo "$frontmatter" | awk '/^skills:/ { on = 1; next } on && /^  - / { sub(/^  - /, ""); print; next } { on = 0 }'); do
    [ -f "$root/skills/$skill/SKILL.md" ] || fail "agents/$name.md preloads $skill, which skills/ does not have"
    if grep -q '^disable-model-invocation: true' "$root/skills/$skill/SKILL.md"; then
      fail "agents/$name.md preloads $skill, which sets disable-model-invocation and so can't be preloaded"
    fi
  done
done
[ -L "$home/.agents/skills/context-transfer" ] || fail "context-transfer is not linked for Codex"
[ -L "$home/.agents/skills/orchestrate" ] || fail "orchestrate is not linked for Codex"
[ ! -e "$home/.gemini" ] || fail "an Antigravity folder was created although Antigravity is not installed"
ls "$home"/.config/countersign/skills/backups/*/claude/orchestrate/SKILL.md >/dev/null 2>&1 || fail "the existing orchestrate folder was not backed up"
grep -q "@$root/rules/code.md" "$home/.claude/CLAUDE.md" || fail "CLAUDE.md was not written from claude/CLAUDE.template.md"
[ "$(readlink "$home/.local/bin/statusline")" = "$root/bin/statusline" ] || fail "statusline is not linked into ~/.local/bin"
[ "$(readlink "$home/.local/bin/gh")" = "$root/bin/gh" ] || fail "gh is not linked into ~/.local/bin"
[ "$(readlink "$home/.local/bin/harness-hook")" = "$root/bin/harness-hook" ] || fail "harness-hook is not linked into ~/.local/bin"
[ "$(readlink "$home/.local/bin/session-state")" = "$root/bin/session-state" ] || fail "session-state is not linked into ~/.local/bin"
codex_block_expected=$(printf '%s\n' '# BEGIN countersign-skills: install.sh manages this block' 'model_auto_compact_token_limit = 200000' 'approval_policy = "never"' 'sandbox_mode = "workspace-write"' '# END countersign-skills')
[ "$(cat "$home/.codex/config.toml")" = "$codex_block_expected" ] || fail "a fresh .codex did not get exactly the managed config.toml block"
codex_hook_command=$(jq -r '.hooks.Stop[0].hooks[0].command' "$root/codex/hooks.json")
jq -e --arg cmd "$codex_hook_command" '(.hooks | keys) == ["PreToolUse","Stop","SubagentStop"] and ([.hooks[][].hooks[].command] | unique) == [$cmd] and .hooks.PreToolUse[0].matcher == "Bash|apply_patch|Edit|Write"' "$home/.codex/hooks.json" >/dev/null || fail "a fresh .codex did not get the hook entries from codex/hooks.json"
HOME=$fake sh -c "$codex_hook_command" </dev/null || fail "the Codex hook command did not fail open without harness-hook"
settings_json="$home/.claude/settings.json"
jq -e '(.hooks.SessionStart | length) == 1 and (.hooks.Stop | length) == 2 and (.hooks.Stop | map(.hooks[0].command) | index("mine-stop") != null) and (.hooks.PreToolUse | length) == 1 and (.hooks.SubagentStop | length) == 1 and .theme == "light" and .worktree.baseRef == "head" and .sandbox.enabled == true and (.permissions.allow | index("Read(//kept)") != null) and (.permissions.allow | index("mcp__context7") != null) and (.permissions.ask | index("Bash(kept-ask *)") != null) and (.permissions.ask == ["Bash(kept-ask *)"]) and (.permissions.deny | index("Read(~/.ssh/**)") != null) and (.sandbox.filesystem.denyRead | index("~/.ssh") != null)' "$settings_json" >/dev/null || fail "settings.json was not merged from settings/claude.json"
jq -e '(.permissions.deny | index("Read(**/.env)") != null) and ([.permissions.deny[] | select(test("^Read\\((\\*\\*/)?\\.env(\\.\\*)?\\)$"))] == ["Read(**/.env)"]) and ([.sandbox.filesystem.allowRead[]? | select(contains(".env"))] == [])' "$settings_json" >/dev/null || fail "settings.json must deny .env at any depth by name, never .env.* (it hides .env.example) or root-only rules, and needs no .env allowRead"
jq -e '(.hooks.SessionEnd | length) == 3 and (.hooks.SessionEnd | map(.hooks[0].command) | index("mine") != null)' "$settings_json" >/dev/null || fail "settings.json replaced the SessionEnd hook the user had instead of joining it"
proj="$home/proj"
mkdir -p "$proj/.claude/.cc-writes" "$proj/a/.claude/.cc-writes" "$proj/b/.claude/.cc-writes" "$proj/c/.claude/.cc-writes" "$proj/node_modules/x/.claude/.cc-writes"
touch "$proj/b/.claude/settings.json" "$proj/c/.claude/.cc-writes/kept"
CLAUDE_PROJECT_DIR=$proj sh -c "$(jq -r '.hooks.SessionEnd[0].hooks[0].command' "$root/claude/settings.json")"
[ -d "$proj/.claude/.cc-writes" ] && [ -d "$proj/node_modules/x/.claude/.cc-writes" ] && [ -f "$proj/c/.claude/.cc-writes/kept" ] || fail "the SessionEnd hook removed the project's own .cc-writes, one under node_modules, or one that holds a file"
[ ! -e "$proj/a/.claude" ] && [ ! -e "$proj/b/.claude/.cc-writes" ] && [ -f "$proj/b/.claude/settings.json" ] || fail "the SessionEnd hook did not remove an empty nested .cc-writes and the .claude it left empty, or removed a .claude that holds a file"
sweep="$home/sweep"
(
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
  git init -q -b main "$sweep"
  printf 'one\n' >"$sweep/a.txt"
  git -C "$sweep" add -A
  git -C "$sweep" commit -q -m "chore: seed"
  git -C "$sweep" worktree add -q -b worktree-agent-done "$sweep/.claude/worktrees/agent-done" HEAD
  git -C "$sweep" worktree add -q -b worktree-agent-open "$sweep/.claude/worktrees/agent-open" HEAD
  printf 'two\n' >"$sweep/.claude/worktrees/agent-done/a.txt"
  printf 'three\n' >"$sweep/.claude/worktrees/agent-open/a.txt"
  printf 'two\n' >"$sweep/a.txt"
  git -C "$sweep" commit -q -am "feat: a to two"
  HOME=$home CLAUDE_PROJECT_DIR=$sweep sh -c "$(jq -r '.hooks.SessionEnd[1].hooks[0].command' "$root/claude/settings.json")"
)
[ ! -e "$sweep/.claude/worktrees/agent-done" ] && [ -d "$sweep/.claude/worktrees/agent-open" ] || fail "the SessionEnd sweep did not remove the landed builder worktree, or removed the unlanded one"
CLAUDE_PROJECT_DIR=$home HOME=$home sh -c "$(jq -r '.hooks.SessionEnd[1].hooks[0].command' "$root/claude/settings.json")" || fail "the SessionEnd sweep failed outside a git repository"
jq -e --slurpfile shipped "$root/claude/settings.json" '($shipped[0].sandbox.filesystem.allowWrite | length) > 0 and ($shipped[0].sandbox.filesystem.allowWrite - .sandbox.filesystem.allowWrite) == []' "$settings_json" >/dev/null || fail "settings.json lost a sandbox.filesystem.allowWrite path that claude/settings.json lists"
jq -e '.skillListingBudgetFraction >= 0.02' "$settings_json" >/dev/null || fail "settings.json must raise skillListingBudgetFraction to 0.02, or a 200K window drops skill descriptions"
ls "$home"/.config/countersign/skills/backups/*/claude-settings/settings.json >/dev/null 2>&1 || fail "the existing settings.json was not backed up"
jq -e --arg installed "Read(/$home/.claude/skills/**)" --arg shipped "Read(/$root/skills/**)" --arg real "Read(/$(cd "$root" && pwd -P)/skills/**)" '.permissions.allow | (index($installed) != null) and (index($shipped) != null) and (index($real) != null)' "$settings_json" >/dev/null || fail "settings.json does not allow reading the installed skills and the folders their links point to"
if user_tmp=$(getconf DARWIN_USER_TEMP_DIR 2>/dev/null); then
  jq -e --arg t "${user_tmp%/}" '.sandbox.filesystem.allowWrite | index($t) != null' "$settings_json" >/dev/null || fail "settings.json does not let the sandbox write the macOS user temp folder"
fi
grep -q '^## Code$' "$home/.codex/AGENTS.md" || fail "AGENTS.md does not expand the code rule"
grep -q '^## Planning and orchestration$' "$home/.codex/AGENTS.md" || fail "AGENTS.md lacks the orchestration rule, which tells Codex to invoke orchestrate"
grep -q '^## Memory$' "$home/.codex/AGENTS.md" && fail "AGENTS.md took the memory rule, which rules.tsv keeps for Claude Code"
grep -q '^@' "$home/.codex/AGENTS.md" && fail "AGENTS.md kept an unexpanded import"
grep -qF "\`$root/rules/reference/responses.md\`" "$home/.codex/AGENTS.md" || fail "AGENTS.md does not name the responses detail by its absolute path"
grep -qF '`reference/' "$home/.codex/AGENTS.md" && fail "AGENTS.md kept a relative reference path"
cut -f1 "$root/rules.tsv" | while read -r rule; do
  [ -f "$root/rules/$rule.md" ] || fail "rules.tsv lists $rule but rules/$rule.md is missing"
done
for file in "$root"/rules/*.md; do
  grep -q "^$(basename "$file" .md)$(printf '\t')" "$root/rules.tsv" || fail "rules.tsv does not list $(basename "$file")"
done
rules_bytes=$(awk -F "$tab" '{ split($2, agents, ","); for (i in agents) if (agents[i] == "claude") print $1 }' "$root/rules.tsv" | while read -r rule; do cat "$root/rules/$rule.md"; done | wc -c | tr -d ' ')
[ "$rules_bytes" -le 3072 ] || fail "the rules rules.tsv marks for claude total $rules_bytes bytes, over 3072"
for path in $(grep -ohE 'reference/[A-Za-z0-9_-]+\.md' "$root"/rules/*.md | sort -u); do
  [ -f "$root/rules/$path" ] || fail "a rule names rules/$path, which does not exist"
done
local_line='If `local.md` exists next to this file, read it; where it disagrees with this file, it wins.'
for skill in "$root"/skills/*/; do
  name=$(basename "$skill")
  grep -q "^$name$(printf '\t')" "$root/skills.tsv" || fail "skills.tsv does not list skills/$name"
  [ "$(tail -n 1 "$skill/SKILL.md")" = "$local_line" ] || fail "skills/$name/SKILL.md does not end with the local.md line"
  [ "$(awk '/^description:/ { print; exit }' "$skill/SKILL.md" | tr -d '\n' | wc -c)" -le 200 ] || fail "skills/$name/SKILL.md has a description line over 200 bytes"
  [ "$(awk '/^name:/ { sub(/^name: */, ""); gsub(/"/, ""); print; exit }' "$skill/SKILL.md")" = "$name" ] || fail "skills/$name/SKILL.md has a frontmatter name that differs from its folder"
  skill_frontmatter=$(sed -n '2,/^---$/p' "$skill/SKILL.md")
  echo "$skill_frontmatter" | grep -E '^[a-z_-]+: [^"]' | grep -qE ': .*(: | #)' && fail "skills/$name/SKILL.md has an unquoted frontmatter value with ': ' or ' #', which strict YAML parsers such as Codex's and skills.sh's reject; wrap it in double quotes"
  if ! echo "$skill_frontmatter" | grep -q '^disable-model-invocation: true'; then
    echo "$skill_frontmatter" | grep -q '^when_to_use: ' || fail "skills/$name/SKILL.md is model-invocable but has no when_to_use"
  fi
done
claude_only_tools='AskUserQuestion|subagent_type|the `?Agent`? tool|`Agent`|the `?Artifact`? tool|`Artifact`'
codex_fallback='^\*\*(Under|On) Codex|without subagents \(Codex'
check_claude_only_tools() {
  tools_root=$1
  tools_tsv=$2
  for skill in "$tools_root"/skills/*/; do
    name=$(basename "$skill")
    awk -F '\t' -v n="$name" '$1 == n { print $3 }' "$tools_tsv" | grep -q 'codex' || continue
    sed -n '2,/^---$/p' "$skill/SKILL.md" | grep -q '^disable-model-invocation: true' && continue
    find "$skill" -name '*.md' | sort | while read -r file; do
      grep -qE "$claude_only_tools" "$file" || continue
      grep -qE "$codex_fallback" "$file" && continue
      first_match=$(grep -nE "$claude_only_tools" "$file" | head -n 1)
      echo "skills/$name/${file#"$skill"}:$first_match: names a Claude-only tool without saying what Codex does instead; add an **Under Codex** paragraph"
    done
  done
}
claude_only_errors=$(check_claude_only_tools "$root" "$root/skills.tsv")
[ -z "$claude_only_errors" ] || fail "$claude_only_errors"
grep -qi 'never start' "$root/skills/qa-tester/SKILL.md" || fail "skills/qa-tester/SKILL.md lost its never-start rule"
invocable=""
for skill in "$root"/skills/*/; do
  name=$(basename "$skill")
  sed -n '2,/^---$/p' "$skill/SKILL.md" | grep -q '^disable-model-invocation: true' && continue
  invocable="$invocable $name"
  pattern="(?:[\\w-]+:)?$name\""
  for kind in fires quiet; do
    case_dir="$root/evals/$name-$kind"
    [ -f "$case_dir/prompt.md" ] || fail "evals/$name-$kind/prompt.md is missing for the model-invocable skill $name"
  done
  fires_grader="$root/evals/$name-fires/graders/skill-fired.md"
  quiet_grader="$root/evals/$name-quiet/graders/skill-quiet.md"
  [ -f "$fires_grader" ] || fail "evals/$name-fires/graders/skill-fired.md is missing for the skill $name"
  [ -f "$quiet_grader" ] || fail "evals/$name-quiet/graders/skill-quiet.md is missing for the skill $name"
  grep -qF "$pattern" "$fires_grader" || fail "the fires grader of $name does not match the skill name $name"
  grep -q 'max: 0' "$fires_grader" && fail "the fires grader of $name caps the Skill calls at zero"
  grep -qF "$pattern" "$quiet_grader" || fail "the quiet grader of $name does not match the skill name $name"
  grep -q 'max: 0' "$quiet_grader" || fail "the quiet grader of $name does not cap the Skill calls at zero"
done
for case_dir in "$root"/evals/*/; do
  case_name=$(basename "$case_dir")
  [ "$case_name" = results ] && continue
  skill_name=${case_name%-fires}
  [ "$skill_name" = "$case_name" ] && skill_name=${case_name%-quiet}
  case " $invocable " in
    *" $skill_name "*) [ "$skill_name" != "$case_name" ] || fail "evals/$case_name is not named after a skill with -fires or -quiet" ;;
    *) fail "evals/$case_name does not belong to an existing model-invocable skill" ;;
  esac
done
"$root/scripts/catalog.sh" --check >/dev/null || fail "catalog.json or a Codex policy file is out of date; run scripts/catalog.sh"
jq -e \
  --argjson skills "$(wc -l <"$root/skills.tsv" | tr -d ' ')" \
  --argjson rules "$(wc -l <"$root/rules.tsv" | tr -d ' ')" \
  --argjson agents "$(ls -1 "$root"/agents/*.md | wc -l | tr -d ' ')" \
  '(.skills | length) == $skills and (.rules | length) == $rules and (.agents | length) == $agents
    and (.skills[] | select(.name == "retro") | .invocation) == "model"
    and (.skills[] | select(.name == "repo-knowledge") | .invocation) == "model"
    and (.skills[] | select(.name == "orchestrate") | .invocation == "model" and .whenToUse != null)
    and (.agents[] | select(.name == "builder") | .model) == "sonnet"' "$root/catalog.json" >/dev/null || fail "catalog.json does not match the skills, rules and agents in the repo"
git -C "$root" check-ignore -q skills/orchestrate/local.md || fail "a skill's local.md is not gitignored"

ln -s "$root/skills/removed-skill" "$home/.claude/skills/removed-skill"
ln -s "$fake/elsewhere" "$home/.claude/skills/foreign-link"
second=$(HOME=$home CLAUDE_CONFIG_DIR= "$root/install.sh")
[ ! -L "$home/.claude/skills/removed-skill" ] || fail "a link to a skill that no longer exists was kept"
[ -L "$home/.claude/skills/foreign-link" ] || fail "a dangling link from outside this repo was removed"
echo "$second" | grep -q '^moved' && fail "a second run moved something"
echo "$second" | grep -q "^ok      $home/.claude/CLAUDE.md" || fail "a second run rewrote an unchanged CLAUDE.md"
echo "$second" | grep -q "^ok      $home/.codex/AGENTS.md" || fail "a second run rewrote an unchanged AGENTS.md"
echo "$second" | grep -q "^ok      $settings_json" || fail "a second run rewrote an unchanged settings.json"
jq '.worktree.baseRef = "changed"' "$settings_json" >"$settings_json.tmp" && mv "$settings_json.tmp" "$settings_json"
rm "$home/.codex/config.toml"
HOME=$home CLAUDE_CONFIG_DIR= "$root/install.sh" --no-settings >/dev/null
[ "$(jq -r .worktree.baseRef "$settings_json")" = changed ] || fail "--no-settings changed settings.json"
[ ! -e "$home/.codex/config.toml" ] || fail "--no-settings wrote the Codex config.toml"

echo edited >"$home/.codex/AGENTS.md"
out=$(HOME=$home CLAUDE_CONFIG_DIR= "$root/install.sh")
echo "$out" | grep -q "^moved   $home/.codex/AGENTS.md" || fail "a changed AGENTS.md was not backed up"
grep -q '^## Code$' "$home/.codex/AGENTS.md" || fail "a changed AGENTS.md was not regenerated"

echo edited >"$home/.claude/CLAUDE.md"
out=$(HOME=$home CLAUDE_CONFIG_DIR= "$root/install.sh")
echo "$out" | grep -q "^moved   $home/.claude/CLAUDE.md" || fail "a changed CLAUDE.md was not backed up"
grep -q "@$root/rules/code.md" "$home/.claude/CLAUDE.md" || fail "a changed CLAUDE.md was not rewritten from claude/CLAUDE.template.md"

out=$(HOME=$home CLAUDE_CONFIG_DIR= "$root/install.sh" --skills human-voice-writing)
echo "$out" | grep -q orchestrate && fail "--skills did not filter"

HOME=$copyhome CLAUDE_CONFIG_DIR= "$root/install.sh" --copy >/dev/null
copied="$copyhome/.claude/skills/orchestrate"
[ -d "$copied" ] && [ ! -L "$copied" ] && cmp -s "$copied/SKILL.md" "$root/skills/orchestrate/SKILL.md" || fail "--copy did not copy orchestrate"
orchestrate_version=$(awk -F "$(printf '\t')" '$1 == "orchestrate" { print $2 }' "$root/skills.tsv")
grep -qF "$(printf 'claude\torchestrate\t%s\tSKILL.md\t%s' "$orchestrate_version" "$(sha256_of "$root/skills/orchestrate/SKILL.md")")" "$copyhome/.config/countersign/skills/manifest.tsv" || fail "the manifest does not record orchestrate's SKILL.md"
cmp -s "$copyhome/.config/countersign/skills/base/claude/orchestrate/SKILL.md" "$root/skills/orchestrate/SKILL.md" || fail "the shipped orchestrate was not kept as the base"
[ -f "$copyhome/.claude/skills/writeups-cleanup/agents/openai.yaml" ] && grep -q "^claude$(printf '\t')writeups-cleanup$(printf '\t').*$(printf '\t')agents/openai.yaml$(printf '\t')" "$copyhome/.config/countersign/skills/manifest.tsv" || fail "--copy did not copy and record a skill's agents/openai.yaml"

echo edited >>"$copied/SKILL.md"
third=$(HOME=$copyhome CLAUDE_CONFIG_DIR= "$root/install.sh" --copy)
echo "$third" | grep -q '^moved' && fail "a second --copy run replaced an edited copy"
[ "$(tail -n 1 "$copied/SKILL.md")" = edited ] || fail "a second --copy run replaced an edited copy"

HOME=$copyhome CLAUDE_CONFIG_DIR= "$root/install.sh" --skills orchestrate >/dev/null
[ -L "$copied" ] || fail "link mode did not take orchestrate back from the copy"
grep -q "^claude$(printf '\t')orchestrate$(printf '\t')" "$copyhome/.config/countersign/skills/manifest.tsv" && fail "link mode did not take orchestrate back from the copy"

for item in install.sh update.sh lib.sh skills.tsv rules.tsv skills rules agents bin claude; do
  cp -R "$root/$item" "$fake/"
done
movehome=$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")
mkdir -p "$movehome/.codex"
HOME=$movehome CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
HOME=$movehome CLAUDE_CONFIG_DIR= "$fake/install.sh" >/dev/null
[ ! -e "$movehome/.config/countersign/skills/originals/CLAUDE.md" ] && [ ! -e "$movehome/.config/countersign/skills/originals/AGENTS.md" ] || fail "installing from a moved copy of the repo kept the generated CLAUDE.md or AGENTS.md as the user's originals"
rm -rf "$movehome"

former=$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")
formerhome=$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")
for item in install.sh lib.sh skills.tsv rules.tsv skills rules agents bin claude; do
  cp -R "$root/$item" "$former/"
done
mkdir -p "$former/skills/retired-skill" "$formerhome/reinstall" "$formerhome/uninstall"
printf -- '---\nname: retired-skill\n---\n' >"$former/skills/retired-skill/SKILL.md"
printf 'retired-skill\t1.0.0\tclaude\n' >>"$former/skills.tsv"
printf '#!/bin/sh\n' >"$former/bin/retired-tool"
HOME=$formerhome/reinstall CLAUDE_CONFIG_DIR= "$former/install.sh" >/dev/null
HOME=$formerhome/uninstall CLAUDE_CONFIG_DIR= "$former/install.sh" >/dev/null
rm -rf "$former"
HOME=$formerhome/reinstall CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
[ ! -L "$formerhome/reinstall/.claude/skills/retired-skill" ] && [ ! -L "$formerhome/reinstall/.local/bin/retired-tool" ] || fail "install.sh kept a dangling link into the folder an earlier run installed from"
jq -e --arg moved "$(basename "$former")/skills" --arg current "Read(/$root/skills/**)" '.permissions.allow | (map(select(contains($moved))) == []) and (index($current) != null)' "$formerhome/reinstall/.claude/settings.json" >/dev/null || fail "install.sh kept the Read rule for the folder an earlier run installed from"
HOME=$formerhome/uninstall CLAUDE_CONFIG_DIR= "$root/uninstall.sh" >/dev/null
[ -z "$(find "$formerhome/uninstall" -type l)" ] || fail "uninstall.sh left a link into the folder an earlier install used"
rm -rf "$formerhome"
HOME=$updhome CLAUDE_CONFIG_DIR= "$fake/install.sh" --copy >/dev/null

prepend_line() {
  { echo "new first line"; cat "$1"; } >"$1.tmp"
  mv "$1.tmp" "$1"
}
replace_second_to_last() {
  lines=$(wc -l <"$1")
  { head -n $((lines - 2)) "$1"; echo "$2"; tail -n 1 "$1"; } >"$1.tmp"
  mv "$1.tmp" "$1"
}
prepend_line "$fake/skills/context-transfer/SKILL.md"
prepend_line "$fake/skills/orchestrate/SKILL.md"
replace_second_to_last "$fake/skills/retro/SKILL.md" "shipped change"
shipped() {
  awk -F "$tab" -v name="$1" '$1 == name { print $2 }' "$root/skills.tsv"
}
awk -F "$tab" -v OFS="$tab" '{ $2 = "99.0.0"; print }' "$fake/skills.tsv" >"$fake/skills.tsv.tmp"
mv "$fake/skills.tsv.tmp" "$fake/skills.tsv"

installed="$updhome/.claude/skills"
echo "my edit" >>"$installed/orchestrate/SKILL.md"
replace_second_to_last "$installed/retro/SKILL.md" "my change"
echo mine >"$installed/orchestrate/local.md"

out=$(HOME=$updhome CLAUDE_CONFIG_DIR= "$fake/update.sh") && status=0 || status=$?
[ "$status" -eq 1 ] || fail "update.sh did not exit 1 on a conflict"
echo "$out" | grep -qx "updated claude context-transfer $(shipped context-transfer) -> 99.0.0" && cmp -s "$installed/context-transfer/SKILL.md" "$fake/skills/context-transfer/SKILL.md" || fail "an untouched copy was not updated"
echo "$out" | grep -q "^merged  claude orchestrate $(shipped orchestrate) -> 99.0.0" \
  && [ "$(head -n 1 "$installed/orchestrate/SKILL.md")" = "new first line" ] \
  && [ "$(tail -n 1 "$installed/orchestrate/SKILL.md")" = "my edit" ] \
  && [ "$(tail -n 1 "$installed/orchestrate/SKILL.md.mine")" = "my edit" ] \
  && [ "$(head -n 1 "$installed/orchestrate/SKILL.md.mine")" != "new first line" ] || fail "an edited copy was not merged cleanly"
echo "$out" | grep -q "^conflict claude retro" && grep -q '^<<<<<<<' "$installed/retro/SKILL.md" && [ -f "$installed/retro/SKILL.md.mine" ] || fail "a conflicting edit was not marked"
[ "$(cat "$installed/orchestrate/local.md")" = mine ] || fail "update.sh touched local.md"
grep -qF "$(printf 'claude\torchestrate\t99.0.0\tSKILL.md\t%s' "$(sha256_of "$fake/skills/orchestrate/SKILL.md")")" "$updhome/.config/countersign/skills/manifest.tsv" || fail "the manifest was not moved to the new version"

cp -R "$installed/orchestrate" "$updhome/orchestrate-before"
second_update=$(HOME=$updhome CLAUDE_CONFIG_DIR= "$fake/update.sh") || true
echo "$second_update" | grep -qx "ok      claude context-transfer 99.0.0" || fail "a second update changed something"
[ "$(find "$installed/orchestrate" -type f | wc -l)" -eq "$(find "$updhome/orchestrate-before" -type f | wc -l)" ] || fail "a second update changed something"
for file in SKILL.md SKILL.md.mine local.md; do
  cmp -s "$installed/orchestrate/$file" "$updhome/orchestrate-before/$file" || fail "a second update changed something"
done

profhome=$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")
extra=$(cd "$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")" && pwd)
trap 'rm -rf "$home" "$copyhome" "$fake" "$updhome" "$profhome" "$extra"' EXIT
prof="$profhome/.config/countersign/profile"
state_dir="$profhome/.config/countersign/skills"
mkdir -p "$prof/bin" "$profhome/.claude" "$profhome/.codex"
printf 'Profile marker\n@{ROOT}/rules/code.md\n' >"$prof/CLAUDE.md"
echo '{"theme": "profile-theme", "permissions": {"allow": ["Read(//profile)"]}, "sandbox": {"filesystem": {"allowWrite": ["~/profile-cache"]}}, "autoMode": {"allow": ["profile rule"]}}' >"$prof/settings.json"
printf '#!/bin/sh\n' >"$prof/bin/profile-tool"
chmod +x "$prof/bin/profile-tool"
for run in 01 02 03 04 05 06 07; do
  mkdir -p "$state_dir/backups/20260101-0000$run"
done
mkdir -p "$extra/skills/extra-skill" "$extra/rules" "$extra/agents"
printf -- '---\nname: extra-skill\ndescription: x\n---\n' >"$extra/skills/extra-skill/SKILL.md"
printf 'extra-skill\t1.0.0\tclaude\n' >"$extra/skills.tsv"
printf '## Extra rule\n' >"$extra/rules/extra-rule.md"
printf 'extra-rule\tclaude,codex\n' >"$extra/rules.tsv"
printf -- '---\nname: extra-agent\ndescription: y\n---\n' >"$extra/agents/extra-agent.md"
"$root/scripts/catalog.sh" "$extra" >/dev/null
jq -e '. == {"schemaVersion":1,"skills":[{"name":"extra-skill","version":"1.0.0","agents":["claude"],"description":"x","whenToUse":null,"invocation":"model","path":"skills/extra-skill"}],"rules":[{"name":"extra-rule","title":"Extra rule","agents":["claude","codex"],"path":"rules/extra-rule.md"}],"agents":[{"name":"extra-agent","description":"y","model":null,"path":"agents/extra-agent.md"}]}' "$extra/catalog.json" >/dev/null || fail "catalog.sh did not write the expected catalog for an addition"
echo '{}' >"$extra/catalog.json"
"$root/scripts/catalog.sh" --check "$extra" >/dev/null 2>&1 && fail "catalog.sh --check passed on a stale catalog"
HOME=$profhome CLAUDE_CONFIG_DIR= "$root/install.sh" --addition "$extra" >/dev/null
[ "$(ls -1 "$state_dir/backups" | wc -l)" -eq 5 ] && [ ! -e "$state_dir/backups/20260101-000001" ] || fail "the backups were not pruned to the newest 5"
grep -qx 'Profile marker' "$profhome/.claude/CLAUDE.md" && grep -qx "@$root/rules/code.md" "$profhome/.claude/CLAUDE.md" || fail "CLAUDE.md was not written from the profile"
grep -qx "@$extra/rules/extra-rule.md" "$profhome/.claude/CLAUDE.md" || fail "the addition's rule was not imported into CLAUDE.md"
grep -qx '## Extra rule' "$profhome/.codex/AGENTS.md" || fail "AGENTS.md did not expand the addition's rule"
jq -e '.theme == "profile-theme" and (.permissions.allow | index("Read(//profile)") != null) and (.permissions.allow | index("mcp__context7") != null)' "$profhome/.claude/settings.json" >/dev/null || fail "the profile's settings were not layered over the repo's"
jq -e --slurpfile shipped "$root/claude/settings.json" '(.sandbox.filesystem.allowWrite | index("~/profile-cache") != null) and ($shipped[0].sandbox.filesystem.allowWrite - .sandbox.filesystem.allowWrite) == [] and (.autoMode.allow | index("profile rule") != null) and ($shipped[0].autoMode.allow - .autoMode.allow) == []' "$profhome/.claude/settings.json" >/dev/null || fail "a profile list hid the repo's entries instead of joining them"
jq -e --arg addition "Read(/$extra/skills/**)" '.permissions.allow | index($addition) != null' "$profhome/.claude/settings.json" >/dev/null || fail "settings.json does not allow reading the addition's skills"
jq -e '.theme == "profile-theme" and (.permissions.allow | index("Read(//profile)") != null)' "$state_dir/settings-layer.json" >/dev/null || fail "the merged settings layer was not recorded"
[ "$(readlink "$profhome/.local/bin/profile-tool")" = "$prof/bin/profile-tool" ] || fail "the profile's bin was not linked"
[ "$(readlink "$profhome/.claude/skills/extra-skill")" = "$extra/skills/extra-skill" ] || fail "the addition's skill was not linked"
[ "$(readlink "$profhome/.claude/agents/extra-agent.md")" = "$extra/agents/extra-agent.md" ] || fail "the addition's agent was not linked"
grep -qxF "$extra" "$state_dir/additions.tsv" || fail "the addition was not recorded"
out=$(HOME=$profhome CLAUDE_CONFIG_DIR= "$root/install.sh")
echo "$out" | grep -q "^ok      $profhome/.claude/skills/extra-skill" || fail "a recorded addition was not installed again"
profsettings="$profhome/.claude/settings.json"
jq '.permissions.allow += ["Read(//saved-later)"] | .sandbox.excludedCommands += ["saved-later *"]' "$profsettings" >"$profsettings.tmp" && mv "$profsettings.tmp" "$profsettings"
echo '{"theme": "profile-theme", "permissions": {"allow": ["Read(//profile-moved)"]}, "sandbox": {"filesystem": {"allowWrite": ["~/profile-moved-cache"]}}}' >"$prof/settings.json"
HOME=$profhome CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
jq -e '(.permissions.allow | index("Read(//profile)") == null) and (.permissions.allow | index("Read(//profile-moved)") != null) and (.permissions.allow | index("Read(//saved-later)") != null) and (.permissions.allow | index("mcp__context7") != null) and .theme == "profile-theme"' "$profsettings" >/dev/null || fail "install.sh kept a rule the previous run merged and this one doesn't, or dropped one saved since"
jq -e '(.sandbox.filesystem.allowWrite | index("~/profile-cache") == null) and (.sandbox.filesystem.allowWrite | index("~/profile-moved-cache") != null) and (.sandbox.filesystem.allowWrite | index("~/.npm") != null) and (.sandbox.excludedCommands | index("saved-later *") != null) and (.sandbox.excludedCommands | index("gh *") != null) and (.autoMode.allow | index("profile rule") == null)' "$profsettings" >/dev/null || fail "install.sh kept a sandbox or auto-mode entry the previous run merged and this one doesn't, or dropped one saved since"
mkdir -p "$extra/skills/how-it-works"
printf -- '---\nname: how-it-works\n---\n' >"$extra/skills/how-it-works/SKILL.md"
printf 'how-it-works\t1.0.0\tclaude\n' >>"$extra/skills.tsv"
HOME=$profhome CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null 2>&1 && fail "an addition's skill that clashes with this repo's was installed"

aghome="$fake/aghome"
mkdir -p "$aghome/.gemini/antigravity-cli"
HOME=$aghome CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
[ -L "$aghome/.gemini/antigravity-cli/skills/context-transfer" ] || fail "context-transfer is not linked for Antigravity"
[ ! -e "$aghome/.gemini/antigravity-cli/skills/codebase-research" ] || fail "codebase-research was linked for Antigravity, which skills.tsv excludes"

cxhome="$fake/cxhome"
cxkeep="$fake/cxkeep"
mkdir -p "$cxhome/.codex"
printf 'approval_policy = "on-request"\nmodel = "m"\n\n[features]\nx = true\n\n[hooks.state."/p/hooks.json:permission_request:0:0"]\ntrusted_hash = "sha256:abc"\n' >"$cxhome/.codex/config.toml"
cp "$cxhome/.codex/config.toml" "$cxhome/config.fixture"
echo '{"hooks": {"PermissionRequest": [{"matcher": "", "hooks": [{"type": "command", "command": "app hook", "timeout": 3600}]}], "PreToolUse": [{"hooks": [{"type": "command", "command": "app pre"}]}]}}' >"$cxhome/.codex/hooks.json"
cp "$cxhome/.codex/hooks.json" "$cxhome/hooks.fixture"
HOME=$cxhome CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
cxconfig="$cxhome/.codex/config.toml"
cxhooks="$cxhome/.codex/hooks.json"
[ "$(head -n 5 "$cxconfig")" = "$codex_block_expected" ] || fail "the managed block is not the first 5 lines of an existing config.toml"
[ "$(grep -c '^approval_policy' "$cxconfig")" -eq 1 ] || fail "a user's top-level approval_policy was kept next to the block's"
grep -qx 'model = "m"' "$cxconfig" || fail "the block replaced a key it does not own"
[ "$(sed -n '/^\[/,$p' "$cxconfig")" = "$(sed -n '/^\[/,$p' "$cxhome/config.fixture")" ] || fail "the managed block changed the tables of config.toml"
jq -e '.hooks.PermissionRequest == [{"matcher": "", "hooks": [{"type": "command", "command": "app hook", "timeout": 3600}]}] and .hooks.PreToolUse[0].hooks[0].command == "app pre" and .hooks.PreToolUse[1].matcher == "Bash|apply_patch|Edit|Write" and (.hooks.PreToolUse | length) == 2 and (.hooks.Stop | length) == 1 and (.hooks.SubagentStop | length) == 1' "$cxhooks" >/dev/null || fail "the Codex hook entries were not appended after the app's"
cp "$cxconfig" "$cxhome/config.after"
cp "$cxhooks" "$cxhome/hooks.after"
out=$(HOME=$cxhome CLAUDE_CONFIG_DIR= "$root/install.sh")
echo "$out" | grep -q "^ok      $cxconfig" || fail "a second run rewrote an unchanged Codex config.toml"
echo "$out" | grep -q "^ok      $cxhooks" || fail "a second run rewrote an unchanged Codex hooks.json"
cmp -s "$cxconfig" "$cxhome/config.after" && cmp -s "$cxhooks" "$cxhome/hooks.after" || fail "a second run changed the Codex files"
HOME=$cxhome CLAUDE_CONFIG_DIR= "$root/uninstall.sh" >/dev/null
cmp -s "$cxconfig" "$cxhome/config.fixture" || fail "uninstall.sh did not put back the config.toml it found"
[ "$(jq -S . "$cxhooks")" = "$(jq -S . "$cxhome/hooks.fixture")" ] || fail "uninstall.sh did not remove exactly its hook entries"
mkdir -p "$cxkeep/.codex"
printf '[approval_policy.granular]\nx = 1\n' >"$cxkeep/.codex/config.toml"
cp "$cxkeep/.codex/config.toml" "$cxkeep/config.fixture"
out=$(HOME=$cxkeep CLAUDE_CONFIG_DIR= "$root/install.sh")
echo "$out" | grep -q "^skipped $cxkeep/.codex/config.toml" || fail "install.sh did not skip a config.toml that sets one of its keys as a table"
cmp -s "$cxkeep/.codex/config.toml" "$cxkeep/config.fixture" || fail "install.sh changed a config.toml it skipped"

cxcase=0
for badhooks in '{ // comment
"hooks": {}}' '[]' '{"hooks": {"Stop": {"a": 1}}}'; do
  cxcase=$((cxcase + 1))
  cxbad="$fake/cxbad$cxcase"
  mkdir -p "$cxbad/.codex"
  printf '%s\n' "$badhooks" >"$cxbad/.codex/hooks.json"
  cp "$cxbad/.codex/hooks.json" "$cxbad/hooks.fixture"
  out=$(HOME=$cxbad CLAUDE_CONFIG_DIR= "$root/install.sh") || fail "install.sh aborted on a hooks.json it cannot merge"
  echo "$out" | grep -q "^skipped $cxbad/.codex/hooks.json (not valid JSON)" || fail "install.sh did not report a hooks.json it cannot merge"
  cmp -s "$cxbad/.codex/hooks.json" "$cxbad/hooks.fixture" || fail "install.sh changed a hooks.json it cannot merge"
  HOME=$cxbad CLAUDE_CONFIG_DIR= "$root/uninstall.sh" >/dev/null || fail "uninstall.sh aborted on a hooks.json it cannot merge"
  cmp -s "$cxbad/.codex/hooks.json" "$cxbad/hooks.fixture" || fail "uninstall.sh changed a hooks.json it cannot merge"
done
cxempty="$fake/cxempty"
mkdir -p "$cxempty/.codex"
: >"$cxempty/.codex/hooks.json"
HOME=$cxempty CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null || fail "install.sh aborted on a 0-byte hooks.json"
jq -e '(.hooks | keys) == ["PreToolUse","Stop","SubagentStop"]' "$cxempty/.codex/hooks.json" >/dev/null || fail "a 0-byte hooks.json did not get the hook entries"

cxarray="$fake/cxarray"
mkdir -p "$cxarray/.codex"
printf 'x = [\n[1,2],\n]\napproval_policy = "on-request"\n\n[features]\ny = 1\n' >"$cxarray/.codex/config.toml"
HOME=$cxarray CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
[ "$(grep -c '^approval_policy' "$cxarray/.codex/config.toml")" -eq 1 ] || fail "a bracket line inside a multi-line array hid a top-level key from the block"
grep -qx '\[1,2\],' "$cxarray/.codex/config.toml" || fail "the multi-line array was changed"
HOME=$cxarray CLAUDE_CONFIG_DIR= "$root/uninstall.sh" >/dev/null
printf 'approval_policy = "on-request"\nx = [\n[1,2],\n]\n\n[features]\ny = 1\n' | cmp -s - "$cxarray/.codex/config.toml" || fail "uninstall.sh did not put the displaced key back above the rest"

cxindent="$fake/cxindent"
mkdir -p "$cxindent/.codex"
printf '  [features]\n  approval_policy = "x"\n' >"$cxindent/.codex/config.toml"
HOME=$cxindent CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
[ "$(tail -n 2 "$cxindent/.codex/config.toml")" = "$(printf '  [features]\n  approval_policy = "x"')" ] || fail "a key inside an indented table was stripped"
[ "$(head -n 1 "$cxindent/.codex/config.toml")" = "$codex_block_begin" ] && [ "$(grep -c 'approval_policy' "$cxindent/.codex/config.toml")" -eq 2 ] || fail "the block was not placed above an indented table"

cxstray="$fake/cxstray"
mkdir -p "$cxstray/.codex"
printf '  approval_policy = "x"\n[features]\ny = 1\n' >"$cxstray/.codex/config.toml"
cp "$cxstray/.codex/config.toml" "$cxstray/config.fixture"
out=$(HOME=$cxstray CLAUDE_CONFIG_DIR= "$root/install.sh")
echo "$out" | grep -q "^skipped $cxstray/.codex/config.toml (could not place the managed block safely" || fail "install.sh did not skip a config.toml with an indented top-level key"
cmp -s "$cxstray/.codex/config.toml" "$cxstray/config.fixture" || fail "install.sh changed a config.toml it could not place the block in"

cxgone="$fake/cxgone"
mkdir -p "$cxgone/.codex"
printf 'approval_policy = "on-request"\nmodel = "m"\n' >"$cxgone/.codex/config.toml"
HOME=$cxgone CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
printf 'model = "m"\n' >"$cxgone/.codex/config.toml"
out=$(HOME=$cxgone CLAUDE_CONFIG_DIR= "$root/uninstall.sh")
echo "$out" | grep -q "^kept    .*codex-config-displaced.toml (the managed block was already gone)" || fail "uninstall.sh did not report the displaced values it kept"
grep -qx 'approval_policy = "on-request"' "$cxgone/.config/countersign/skills/codex-config-displaced.toml" || fail "uninstall.sh deleted the displaced values after the block was already gone"

cxtrust="$fake/cxtrust"
cxtrustcodex="$cxtrust/.codex"
cxshadowa="$cxtrust/.t3/userdata/providers/codex/codex_a/shadow"
cxshadowb="$cxtrust/.t3/userdata/providers/codex/codex_b/shadow"
mkdir -p "$cxtrustcodex"
printf '[hooks.state."%s/hooks.json:stop:0:0"]\ntrusted_hash = "sha256:aa"\n\n[hooks.state."/other/hooks.json:pre_tool_use:0:0"]\ntrusted_hash = "sha256:bb"\n' "$cxtrustcodex" >"$cxtrustcodex/config.toml"
HOME=$cxtrust CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
mkdir -p "$cxshadowa" "$cxshadowb"
ln -s "$cxtrustcodex/hooks.json" "$cxshadowa/hooks.json"
ln -s "$cxtrustcodex/config.toml" "$cxshadowa/config.toml"
cp "$cxtrustcodex/hooks.json" "$cxshadowb/hooks.json"
grep '^\[hooks\.state' "$cxtrustcodex/config.toml" >"$cxtrust/tables.before"
out=$(HOME=$cxtrust CLAUDE_CONFIG_DIR= "$root/install.sh")
[ "$(echo "$out" | grep -c "^trust   Codex skips .* in $cxtrustcodex/hooks.json ")" -eq 1 ] || fail "install.sh did not print exactly one trust line for the Codex home"
echo "$out" | grep "^trust   Codex skips .* in $cxtrustcodex/hooks.json " | grep -q "2 hooks.*(pre_tool_use:0:0, subagent_stop:0:0).*CODEX_HOME=$cxtrustcodex codex" || fail "the trust line for the Codex home did not name its two untrusted hooks"
echo "$out" | grep "^trust   Codex skips 3 hooks in $cxshadowa/hooks.json " | grep -q "(pre_tool_use:0:0, stop:0:0, subagent_stop:0:0).*CODEX_HOME=$cxshadowa codex" || fail "install.sh did not name the three untrusted hooks of the T3 shadow home"
echo "$out" | grep -q "$cxshadowb" && fail "install.sh named a shadow home whose hooks.json is a copy, not a link"
grep '^\[hooks\.state' "$cxtrustcodex/config.toml" >"$cxtrust/tables.after"
cmp -s "$cxtrust/tables.before" "$cxtrust/tables.after" || fail "install.sh changed the hooks.state tables of config.toml"
grep -q 'trusted_hash = "sha256:aa"' "$cxtrustcodex/config.toml" && [ "$(grep -c trusted_hash "$cxtrustcodex/config.toml")" -eq 2 ] || fail "install.sh wrote a trusted_hash"

cxtrusted="$fake/cxtrusted"
cxtrustedcodex="$cxtrusted/.codex"
mkdir -p "$cxtrustedcodex"
HOME=$cxtrusted CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
printf '[hooks.state]\n"%s/hooks.json:subagent_stop:0:0" = { enabled = true, trusted_hash = "sha256:x" }\n\n[hooks.state."%s/hooks.json:pre_tool_use:0:0"]\ntrusted_hash = "sha256:y"\n\n[hooks.state."%s/hooks.json:stop:0:0"]\ntrusted_hash = "sha256:z"\n' "$cxtrustedcodex" "$cxtrustedcodex" "$cxtrustedcodex" >>"$cxtrustedcodex/config.toml"
out=$(HOME=$cxtrusted CLAUDE_CONFIG_DIR= "$root/install.sh")
echo "$out" | grep -q '^trust   Codex skips' && fail "install.sh named hooks that all have a trust entry"

cxfrag="$fake/cxfrag"
cxfragfile="$cxfrag/.config/countersign/profile/codex/config.toml"
cxfragconfig="$cxfrag/.codex/config.toml"
mkdir -p "$cxfrag/.codex" "$(dirname "$cxfragfile")"
printf 'approval_policy = "on-request"\nmodel = "m"\n\n[features]\nx = true\n\n[plugins."visualize@openai-bundled"]\nenabled = true\n' >"$cxfragconfig"
cp "$cxfragconfig" "$cxfrag/config.fixture"
printf '# profile choices\nmodel = "gpt-6"\n\n[plugins."visualize@openai-bundled"]\nenabled = false\n\n[ plugins . "other@openai-bundled" ]\nenabled = false\n' >"$cxfragfile"
HOME=$cxfrag CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
{
  printf '%s\n' "$codex_block_begin" 'model_auto_compact_token_limit = 200000' 'approval_policy = "never"' 'sandbox_mode = "workspace-write"' 'model = "gpt-6"' "$codex_block_end"
  printf '\n[features]\nx = true\n\n[plugins."visualize@openai-bundled"]\nenabled = false\n\n[plugins."other@openai-bundled"]\nenabled = false\n'
} >"$cxfrag/config.expected"
cmp -s "$cxfragconfig" "$cxfrag/config.expected" || fail "the profile's codex/config.toml was not merged into config.toml as a block key and two table upserts"
out=$(HOME=$cxfrag CLAUDE_CONFIG_DIR= "$root/install.sh")
echo "$out" | grep -q "^ok      $cxfragconfig" || fail "a second run with an unchanged codex fragment rewrote config.toml"
HOME=$cxfrag CLAUDE_CONFIG_DIR= "$root/uninstall.sh" >/dev/null
cmp -s "$cxfragconfig" "$cxfrag/config.fixture" || fail "uninstall.sh did not restore config.toml byte for byte after the codex fragment"
[ ! -e "$cxfrag/.config/countersign/skills/codex-config-upserts.tsv" ] || fail "uninstall.sh left the upsert record behind"

HOME=$cxfrag CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
printf '\n[hooks.state."x"]\ntrusted_hash = "sha256:def"\n' >>"$cxfragconfig"
cp "$cxfragconfig" "$cxfrag/config.codex-written"
out=$(HOME=$cxfrag CLAUDE_CONFIG_DIR= "$root/install.sh")
echo "$out" | grep -q "^ok      $cxfragconfig" || fail "a table Codex added between runs made the next run rewrite config.toml"
cmp -s "$cxfragconfig" "$cxfrag/config.codex-written" || fail "a run changed the table Codex added between runs"
printf '# profile choices\nmodel = "gpt-6"\n\n[plugins."other@openai-bundled"]\nenabled = false\n' >"$cxfragfile"
HOME=$cxfrag CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
grep -qx 'enabled = true' "$cxfragconfig" || fail "a key dropped from the codex fragment was not restored to the original line"
grep -qx '\[hooks.state."x"\]' "$cxfragconfig" || fail "a table Codex added between runs did not survive a codex fragment change"
HOME=$cxfrag CLAUDE_CONFIG_DIR= "$root/uninstall.sh" >/dev/null
{
  cat "$cxfrag/config.fixture"
  printf '\n[hooks.state."x"]\ntrusted_hash = "sha256:def"\n'
} >"$cxfrag/config.expected"
cmp -s "$cxfragconfig" "$cxfrag/config.expected" || fail "uninstall.sh did not restore the fixture plus the table Codex added"

cxinsert="$fake/cxinsert"
cxinsertfile="$cxinsert/.config/countersign/profile/codex/config.toml"
mkdir -p "$cxinsert/.codex" "$(dirname "$cxinsertfile")"
printf '[features]\nx = true\ny = 1\n' >"$cxinsert/.codex/config.toml"
cp "$cxinsert/.codex/config.toml" "$cxinsert/config.fixture"
printf '[features]\nz = 3\ny = 2\n' >"$cxinsertfile"
HOME=$cxinsert CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
[ "$(sed -n '/^\[features\]/,$p' "$cxinsert/.codex/config.toml")" = "$(printf '[features]\nz = 3\nx = true\ny = 2')" ] || fail "a new table key was not inserted right after its header, or an existing key was not replaced in place"
HOME=$cxinsert CLAUDE_CONFIG_DIR= "$root/uninstall.sh" >/dev/null
cmp -s "$cxinsert/.codex/config.toml" "$cxinsert/config.fixture" || fail "uninstall.sh did not delete an inserted key and restore a replaced line"

cxbadfrag="$fake/cxbadfrag"
cxbadfragfile="$cxbadfrag/.config/countersign/profile/codex/config.toml"
mkdir -p "$cxbadfrag/.codex" "$(dirname "$cxbadfragfile")"
printf 'model = "m"\n' >"$cxbadfrag/.codex/config.toml"
cp "$cxbadfrag/.codex/config.toml" "$cxbadfrag/config.fixture"
printf '[plugins."a"]\nenabled = false\nnot a key value pair\n' >"$cxbadfragfile"
if HOME=$cxbadfrag CLAUDE_CONFIG_DIR= "$root/install.sh" >"$cxbadfrag/out" 2>"$cxbadfrag/err"; then
  fail "install.sh went on with a malformed codex fragment"
fi
grep -q "config.toml line 3:" "$cxbadfrag/err" || fail "install.sh did not name the file and line of a malformed codex fragment"
cmp -s "$cxbadfrag/.codex/config.toml" "$cxbadfrag/config.fixture" || fail "install.sh changed config.toml before it stopped on a malformed codex fragment"

cxsetup() {
  cxdir="$fake/$1"
  cxprofilefile="$cxdir/.config/countersign/profile/codex/config.toml"
  cxtoml="$cxdir/.codex/config.toml"
  mkdir -p "$cxdir/.codex" "$(dirname "$cxprofilefile")"
  printf '%b' "$2" >"$cxtoml"
  cp "$cxtoml" "$cxdir/config.fixture"
  printf '%b' "$3" >"$cxprofilefile"
}
cxinstall() {
  HOME=$cxdir CLAUDE_CONFIG_DIR= "$root/install.sh"
}
cxuninstall() {
  HOME=$cxdir CLAUDE_CONFIG_DIR= "$root/uninstall.sh" >/dev/null
}

for cxvalue in 'truex' 'falsey' '"a" junk' '1 2' '[1] x' '-' '+' '[1,' '"open' '[}' '{]' '[1, {a = 1]}' '{' '0x_' '0o' '01' '00' '1__0' '[1,,2]' '[,]' '{a = }' '{a = 1,}' '{= 1}' '2026-99-99' '25:00:00' '2026-11-32' '2026-00-10' '2026-02-31' '2025-02-29' '2026-04-31' '1900-02-29' '2026-11-13T24:00:00Z' '2026-11-13T01:60:00Z' '2026-11-13T01:02:03+24:00' '{a = 1 b = 2}' '[1 2]' '{a}' '[1, # c'; do
  cxsetup cxvalue '[t]\nk = 0\n' "[t]\nk = $cxvalue\n"
  if cxinstall >/dev/null 2>"$cxdir/err"; then
    fail "install.sh accepted the codex fragment value: $cxvalue"
  fi
  grep -q "config.toml line 2:" "$cxdir/err" || fail "install.sh did not name line 2 for the codex fragment value: $cxvalue"
  cmp -s "$cxtoml" "$cxdir/config.fixture" || fail "install.sh changed config.toml for the codex fragment value: $cxvalue"
done
for cxvalue in 'true' '-1' '0x1F' '1_000' '1.5e3' '-inf' 'nan' '1979-05-27' '2024-02-29' '2000-02-29' '2026-01-31' '1979-05-27T07:32:00Z' '07:32:00' '"a" # note' "'lit'" '[1, 2] # note' '{ a = 1 }' '"""a"""' '0' '-0' '0b1' '0o7' '0x1_F' '0.5' '[1, {a = [2]}]' '{ a = "]" }' '[1, 2,]' '[[1], {a = 1}]' '{a = 1, b.c = "x"}' '2026-11-13T01:02:03Z' '{}' '[]' '[ ]' '{ "q.x" = 1, '"'"'l'"'"'.m = [] }' '[1979-05-27 07:32:00Z, 07:32:00.5]' '2026-11-13T23:59:59-23:59' '[ 1 , 2 ] # c'; do
  cxsetup cxvalue '[t]\nk = 0\n' "[t]\nk = $cxvalue\n"
  cxinstall >/dev/null 2>&1 || fail "install.sh rejected the valid codex fragment value: $cxvalue"
  grep -qxF "k = $cxvalue" "$cxtoml" || fail "install.sh did not write the valid codex fragment value: $cxvalue"
done

cxsetup cxspan '[t]\nk = [\n  "a\\\\b",\n  2,\n]\nafter = 1\n' '[t]\nk = 5\n'
cxinstall >/dev/null
[ "$(sed -n '/^\[t\]/,$p' "$cxtoml")" = "$(printf '[t]\nk = 5\nafter = 1')" ] || fail "replacing a multi-line key left the tail of its old value behind"
cxuninstall
cmp -s "$cxtoml" "$cxdir/config.fixture" || fail "uninstall.sh did not restore a multi-line value it replaced"

cxsetup cxinherit '[features]\nx = true\n' '[n]\na = 1\n'
cxinstall >/dev/null
printf '[n]\nb = 2\n' >"$cxprofilefile"
cxinstall >/dev/null
cxuninstall
cmp -s "$cxtoml" "$cxdir/config.fixture" || fail "uninstall.sh left an empty table or blank line when the fragment moved its keys inside a table an earlier run added"

cxsetup cxquotes "[plugins.'v@o']\nenabled = true\n" '[plugins."v@o"]\nenabled = false\n'
cxinstall >/dev/null
[ "$(grep -c '^\[plugins' "$cxtoml")" -eq 1 ] || fail "a literal-quoted table header and a basic-quoted fragment header were treated as two tables"
grep -qx 'enabled = false' "$cxtoml" || fail "the fragment value did not reach the literal-quoted table"
cxuninstall
cmp -s "$cxtoml" "$cxdir/config.fixture" || fail "uninstall.sh did not restore a literal-quoted table"

cxsetup cxdisplaced 'model = "m"\n\n[features]\nx = 1\n' 'model = "p"\n'
cxinstall >/dev/null
rm "$cxprofilefile"
out=$(cxinstall)
echo "$out" | grep -q "^restored" || fail "install.sh did not report restoring a displaced key the block no longer holds"
[ "$(grep -c '^model =' "$cxtoml")" -eq 1 ] && grep -qx 'model = "m"' "$cxtoml" || fail "a displaced key was not put back once the fragment dropped its block key"
[ ! -s "$cxdir/.config/countersign/skills/codex-config-displaced.toml" ] || fail "a restored displaced line stayed in codex-config-displaced.toml"
cxuninstall
cmp -s "$cxtoml" "$cxdir/config.fixture" || fail "uninstall.sh did not restore the config after a displaced key came back early"

cxsetup cxmulti 'notify = [\n  "a",\n  "b",\n]\n\n[features]\nx = 1\n' 'notify = ["x"]\n'
cxinstall >/dev/null
! grep -qx '  "a",' "$cxtoml" || fail "a displaced multi-line value left its continuation lines in config.toml"
[ "$(sed -n "/^$codex_block_end\$/,\$p" "$cxtoml")" = "$(printf '%s\n\n[features]\nx = 1' "$codex_block_end")" ] || fail "a displaced multi-line value left lines below the managed block"
[ "$(cat "$cxdir/.config/countersign/skills/codex-config-displaced.toml")" = "$(printf 'notify = [\n  "a",\n  "b",\n]')" ] || fail "a displaced multi-line value was not kept whole in codex-config-displaced.toml"
out=$(cxinstall)
echo "$out" | grep -q "^ok      $cxtoml" || fail "a second run rewrote config.toml after displacing a multi-line value"
rm "$cxprofilefile"
cxinstall >/dev/null
[ "$(sed -n "/^$codex_block_end\$/,\$p" "$cxtoml")" = "$(printf '%s\nnotify = [\n  "a",\n  "b",\n]\n\n[features]\nx = 1' "$codex_block_end")" ] || fail "a displaced multi-line value was not restored whole once the fragment dropped its key"
[ ! -s "$cxdir/.config/countersign/skills/codex-config-displaced.toml" ] || fail "a restored multi-line value stayed in codex-config-displaced.toml"
cxuninstall
cmp -s "$cxtoml" "$cxdir/config.fixture" || fail "uninstall.sh did not restore a config whose multi-line value was displaced and restored"

cxsetup cxmultiout 'notify = [\n  "a",\n  "b",\n]\n' 'notify = ["x"]\n'
cxinstall >/dev/null
cxuninstall
cmp -s "$cxtoml" "$cxdir/config.fixture" || fail "uninstall.sh did not restore a displaced multi-line value byte for byte"

cxsetup cxreadd 'approval_policy = "on-request"\n' ''
cxinstall >/dev/null
printf 'approval_policy = "later"\n' >>"$cxtoml"
cxinstall >/dev/null
[ "$(grep -c '^approval_policy' "$cxdir/.config/countersign/skills/codex-config-displaced.toml")" -eq 1 ] || fail "a key re-added at top level was displaced a second time"
cxuninstall
cmp -s "$cxtoml" "$cxdir/config.fixture" || fail "uninstall.sh did not restore the original line of a key re-added at top level"

cxsetup cxequals '"a=b" = [\n[plugins.zz]\n]\n\n[features]\nx = 1\n' '[plugins.zz]\nenabled = false\n'
cxinstall >/dev/null
[ "$(sed -n '/^"a=b"/,/^\]/p' "$cxtoml")" = "$(printf '"a=b" = [\n[plugins.zz]\n]')" ] || fail "a quoted key containing = hid its multi-line array from the table scan"
[ "$(tail -n 2 "$cxtoml")" = "$(printf '[plugins.zz]\nenabled = false')" ] || fail "the fragment table was not appended after a quoted key containing ="
cxuninstall
cmp -s "$cxtoml" "$cxdir/config.fixture" || fail "uninstall.sh did not restore a config with a quoted key containing ="

unhome=$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")
trap 'rm -rf "$home" "$copyhome" "$fake" "$updhome" "$profhome" "$extra" "$unhome"' EXIT
mkdir -p "$unhome/.claude/skills" "$unhome/.codex"
echo 'my own instructions' >"$unhome/.claude/CLAUDE.md"
echo '{"theme": "light", "worktree": {"baseRef": "mine"}, "permissions": {"allow": ["Read(//mine)"]}, "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "mine-stop"}]}]}}' >"$unhome/.claude/settings.json"
ln -s "$fake/elsewhere" "$unhome/.claude/skills/foreign-link"
HOME=$unhome CLAUDE_CONFIG_DIR= "$root/install.sh" >/dev/null
unsettings="$unhome/.claude/settings.json"
jq '.model = "added-later" | .permissions.defaultMode = "changed-later"' "$unsettings" >"$unsettings.tmp" && mv "$unsettings.tmp" "$unsettings"
HOME=$unhome CLAUDE_CONFIG_DIR= "$root/uninstall.sh" >/dev/null
[ ! -e "$unhome/.claude/skills/orchestrate" ] && [ ! -L "$unhome/.claude/skills/orchestrate" ] || fail "uninstall.sh left a skill link"
[ ! -L "$unhome/.claude/agents/builder.md" ] && [ ! -L "$unhome/.local/bin/statusline" ] && [ ! -L "$unhome/.local/bin/gh" ] && [ ! -L "$unhome/.local/bin/harness-hook" ] || fail "uninstall.sh left an agent or bin link"
[ -L "$unhome/.claude/skills/foreign-link" ] || fail "uninstall.sh removed a link it did not make"
[ "$(cat "$unhome/.claude/CLAUDE.md")" = 'my own instructions' ] || fail "uninstall.sh did not put back the original CLAUDE.md"
[ ! -e "$unhome/.codex/AGENTS.md" ] || fail "uninstall.sh left a generated AGENTS.md"
[ ! -e "$unhome/.codex/config.toml" ] && [ ! -e "$unhome/.codex/hooks.json" ] || fail "uninstall.sh left the Codex config.toml or hooks.json that the install had created"
jq -e '.theme == "light" and .worktree.baseRef == "mine" and .permissions.allow == ["Read(//mine)"] and .hooks.Stop == [{"hooks": [{"type": "command", "command": "mine-stop"}]}] and ((.hooks | has("SessionStart") or has("SessionEnd") or has("PreToolUse") or has("SubagentStop")) | not) and .model == "added-later" and .permissions.defaultMode == "changed-later" and (has("sandbox") | not) and (.permissions | has("deny") | not)' "$unsettings" >/dev/null || fail "uninstall.sh did not remove exactly the merged settings"
ls "$unhome"/.config/countersign/skills/backups/*/claude-settings/settings.json >/dev/null 2>&1 || fail "uninstall.sh did not back up settings.json first"
copies_before=$(awk -F "$tab" '!seen[$1 FS $2]++' "$copyhome/.config/countersign/skills/manifest.tsv" | wc -l)
HOME=$copyhome CLAUDE_CONFIG_DIR= "$root/uninstall.sh" >/dev/null
[ "$copies_before" -gt 0 ] && [ ! -e "$copyhome/.claude/skills/context-transfer" ] && ls "$copyhome"/.config/countersign/skills/backups/*/claude/context-transfer/SKILL.md >/dev/null 2>&1 || fail "uninstall.sh did not move a copy to the backup folder"
[ ! -e "$copyhome/.config/countersign/skills/manifest.tsv" ] || fail "uninstall.sh left the copies' manifest"
[ ! -e "$copyhome/.claude/settings.json" ] || fail "uninstall.sh left an empty settings.json that the install had created"

land=$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")
trap 'rm -rf "$home" "$copyhome" "$fake" "$updhome" "$profhome" "$extra" "$unhome" "$land"' EXIT
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
git init -q "$land/main"
printf 'one\n' >"$land/main/kept.txt"
printf 'two\n' >"$land/main/edited.txt"
printf 'three\n' >"$land/main/deleted.txt"
git -C "$land/main" add -A
git -C "$land/main" commit -q -m init
git -C "$land/main" worktree add -q --detach "$land/unit" HEAD
printf 'two, edited\n' >"$land/unit/edited.txt"
rm "$land/unit/deleted.txt"
mkdir "$land/unit/new"
printf 'four\n' >"$land/unit/new/added.txt"
(cd "$land/main" && "$root/skills/orchestrate/scripts/land-worktree" "$land/unit") >/dev/null || fail "land-worktree refused a clean worktree"
[ "$(cat "$land/main/edited.txt")" = "two, edited" ] && [ ! -e "$land/main/deleted.txt" ] && [ "$(cat "$land/main/new/added.txt")" = four ] || fail "land-worktree did not copy the worktree's changes"
[ "$(git -C "$land/main" diff --cached --name-only | tr '\n' ' ')" = "deleted.txt edited.txt new/added.txt " ] || fail "land-worktree did not stage exactly the worktree's changes"
git -C "$land/main" commit -q -m landed
git -C "$land/main" worktree add -q --detach "$land/stale" HEAD
printf 'one, from the unit\n' >"$land/stale/kept.txt"
printf 'one, on the branch\n' >"$land/main/kept.txt"
git -C "$land/main" commit -q -am moved
(cd "$land/main" && "$root/skills/orchestrate/scripts/land-worktree" "$land/stale") >/dev/null 2>&1 && fail "land-worktree copied over a file changed on the branch"
[ "$(cat "$land/main/kept.txt")" = "one, on the branch" ] || fail "land-worktree changed a file it refused to land"
git -C "$land/main" worktree add -q --detach "$land/committed" HEAD
printf 'five\n' >"$land/committed/other.txt"
git -C "$land/committed" add -A
git -C "$land/committed" commit -q -m unit
(cd "$land/main" && "$root/skills/orchestrate/scripts/land-worktree" "$land/committed") >/dev/null 2>&1 && fail "land-worktree landed a worktree that holds commits"
[ ! -e "$land/main/other.txt" ] || fail "land-worktree landed a worktree that holds commits"

slhome=$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")
trap 'rm -rf "$home" "$copyhome" "$fake" "$updhome" "$profhome" "$extra" "$unhome" "$land" "$slhome"' EXIT
status_input='{"model": {"display_name": "Opus"}, "context_window": {"used_percentage": 12.7}, "rate_limits": {"five_hour": {"used_percentage": 41.6, "resets_at": 1791003600}, "seven_day": {"used_percentage": 72.5, "resets_at": 1791400000}}}'
out=$(echo "$status_input" | HOME=$slhome CLAUDE_CONFIG_DIR=/x/.claude-work "$root/bin/statusline")
[ "$out" = "$(printf 'Opus · ctx 12%% · 5h 58%% left · 7d \033[33m27%% left\033[0m')" ] || fail "statusline did not print the model, the context used and the limits left"
recorded="$slhome/.config/countersign/rate-limits/-x--claude-work.json"
jq -e '.schemaVersion == 1 and .configDir == "/x/.claude-work" and (.updatedAt | type) == "number" and .rateLimits.five_hour.used_percentage == 41.6 and .rateLimits.seven_day.resets_at == 1791400000' "$recorded" >/dev/null || fail "statusline did not record rate_limits for its config dir"
[ "$(ls -A "$slhome/.config/countersign/rate-limits")" = "-x--claude-work.json" ] || fail "statusline left a temp file next to the record"
out=$(echo '{"rate_limits": {"five_hour": {"used_percentage": 90}}}' | HOME=$slhome CLAUDE_CONFIG_DIR= "$root/bin/statusline")
[ "$out" = "$(printf '5h \033[31m10%% left\033[0m')" ] || fail "statusline did not show a nearly spent limit in red"
[ -f "$slhome/.config/countersign/rate-limits/$(printf '%s' "$slhome/.claude" | tr -c 'A-Za-z0-9' '-').json" ] || fail "statusline did not default the config dir to ~/.claude"
rm -rf "$slhome/.config"
out=$(echo '{"model": {"display_name": "Opus"}}' | HOME=$slhome CLAUDE_CONFIG_DIR= "$root/bin/statusline")
[ "$out" = Opus ] && [ ! -e "$slhome/.config" ] || fail "statusline wrote a record although the input had no rate_limits"
out=$(echo "$status_input" | HOME=$slhome CLAUDE_CONFIG_DIR=/x/.other "$root/bin/statusline" --wrap 'jq -r .model.display_name; echo wrapped')
[ "$out" = "$(printf 'Opus\nwrapped')" ] || fail "statusline --wrap did not print the wrapped command's output"
[ -f "$slhome/.config/countersign/rate-limits/-x--other.json" ] || fail "statusline --wrap did not record rate_limits"

badcat=$(mktemp -d "${TMPDIR:-/tmp}/countersign-skills.XXXXXX")
trap 'rm -rf "$home" "$copyhome" "$fake" "$updhome" "$profhome" "$extra" "$unhome" "$land" "$slhome" "$badcat"' EXIT
mkdir -p "$badcat/skills/bad"
printf 'bad\t1.0.0\tclaude,codex\n' >"$badcat/skills.tsv"
printf -- '---\nname: bad\ndescription: one line\nwhen_to_use: x\n---\nAsk with AskUserQuestion.\n' >"$badcat/skills/bad/SKILL.md"
[ -n "$(check_claude_only_tools "$badcat" "$badcat/skills.tsv")" ] || fail "the Claude-only tool check passed a skill with no Codex paragraph"
printf '**Under Codex**\n' >>"$badcat/skills/bad/SKILL.md"
[ -z "$(check_claude_only_tools "$badcat" "$badcat/skills.tsv")" ] || fail "the Claude-only tool check failed a skill with a Codex paragraph"
printf 'bad\t1.0.0\tclaude\n' >"$badcat/skills.tsv"
printf -- '---\nname: bad\ndescription: >\n  folded\n---\n' >"$badcat/skills/bad/SKILL.md"
if badcat_err=$("$root/scripts/catalog.sh" "$badcat" 2>&1 >/dev/null); then
  fail "catalog.sh accepted a block scalar description"
fi
echo "$badcat_err" | grep -q 'skills/bad/SKILL.md:3' || fail "catalog.sh did not name the line of an unreadable value"
printf 'bad\t1.0.0claude\n' >"$badcat/skills.tsv"
printf -- '---\nname: bad\ndescription: one line\n---\n' >"$badcat/skills/bad/SKILL.md"
if badcat_err=$("$root/scripts/catalog.sh" "$badcat" 2>&1 >/dev/null); then
  fail "catalog.sh accepted a skills.tsv row with a missing tab"
fi
echo "$badcat_err" | grep -q 'skills.tsv:1' || fail "catalog.sh did not name the malformed skills.tsv line"
rm "$badcat/skills.tsv"
mkdir -p "$badcat/rules"
printf 'bad\n' >"$badcat/rules.tsv"
printf '## Bad\n' >"$badcat/rules/bad.md"
if badcat_err=$("$root/scripts/catalog.sh" "$badcat" 2>&1 >/dev/null); then
  fail "catalog.sh accepted a rules.tsv row without agents"
fi
echo "$badcat_err" | grep -q 'rules.tsv:1' || fail "catalog.sh did not name the malformed rules.tsv line"

rm -rf "$badcat/rules" "$badcat/rules.tsv" "$badcat/skills" "$badcat/catalog.json"
mkdir -p "$badcat/skills/slash" "$badcat/skills/open"
printf -- '---\nname: slash\ndescription: x\ndisable-model-invocation: true\n---\n' >"$badcat/skills/slash/SKILL.md"
printf -- '---\nname: open\ndescription: y\nwhen_to_use: z\n---\n' >"$badcat/skills/open/SKILL.md"
printf 'slash\t1.0.0\tclaude,codex\nopen\t1.0.0\tclaude,codex\n' >"$badcat/skills.tsv"
slash_policy="$badcat/skills/slash/agents/openai.yaml"
"$root/scripts/catalog.sh" "$badcat" >/dev/null
printf 'policy:\n  allow_implicit_invocation: false\n' | cmp -s - "$slash_policy" || fail "catalog.sh did not hide a slash-only skill from Codex"
[ ! -e "$badcat/skills/open/agents" ] || fail "catalog.sh wrote a Codex policy for a model-invocable skill"
"$root/scripts/catalog.sh" --check "$badcat" >/dev/null || fail "catalog.sh --check failed right after a run"
rm "$slash_policy"
if "$root/scripts/catalog.sh" --check "$badcat" >/dev/null 2>&1; then
  fail "catalog.sh --check passed without a slash-only skill's Codex policy"
fi
[ ! -e "$slash_policy" ] || fail "catalog.sh --check wrote a file"
"$root/scripts/catalog.sh" "$badcat" >/dev/null
echo 'policy: {}' >"$slash_policy"
if badcat_err=$("$root/scripts/catalog.sh" --check "$badcat" 2>&1 >/dev/null); then
  fail "catalog.sh --check passed an edited Codex policy"
fi
echo "$badcat_err" | grep -q 'skills/slash/agents/openai.yaml' || fail "catalog.sh --check passed an edited Codex policy"
"$root/scripts/catalog.sh" "$badcat" >/dev/null
printf 'policy:\n  allow_implicit_invocation: false\n' | cmp -s - "$slash_policy" || fail "catalog.sh did not restore an edited Codex policy"
cp -R "$badcat/skills/slash/agents" "$badcat/skills/open/agents"
if badcat_err=$("$root/scripts/catalog.sh" "$badcat" 2>&1 >/dev/null); then
  fail "catalog.sh accepted a Codex policy that hides a model-invocable skill"
fi
echo "$badcat_err" | grep -q 'skills/open/agents/openai.yaml:1' || fail "catalog.sh did not name the policy file"

echo "test.sh: ok"
