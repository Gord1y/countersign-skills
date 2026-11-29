#!/bin/sh
set -eu

root=$(cd "$(dirname "$0")/.." && pwd -P)
skill=$root/skills/orchestrate
failures=0

fail() {
  echo "test-orchestrate-refs: $1" >&2
  failures=$((failures + 1))
}

for file in "$skill/SKILL.md" "$skill"/references/*.md "$skill"/playbooks/*.md; do
  for path in $(grep -oE '(references|playbooks)/[A-Za-z0-9._-]+\.md' "$file" | sort -u); do
    [ -f "$skill/$path" ] || fail "$file names $path, which does not exist"
  done
done

if grep -rl 'orchestrator-mode\.md' "$root" --exclude-dir=.git --exclude=test-orchestrate-refs.sh >/dev/null 2>&1; then
  fail "a file still names orchestrator-mode.md"
fi

if [ "$failures" -ne 0 ]; then
  exit 1
fi
echo "test-orchestrate-refs: ok"
