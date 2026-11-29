#!/bin/sh
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
lint="$root/skills/context-transfer/scripts/handoff-lint"
work=$(mktemp -d "${TMPDIR:-/tmp}/test-handoff-lint.XXXXXX")
trap 'rm -rf "$work"' EXIT
failures=0

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export HOME="$work/home"
mkdir -p "$HOME"
: >"$work/empty.md"

fail() {
  echo "test-handoff-lint: $1" >&2
  failures=$((failures + 1))
}

run() {
  status=0
  "$lint" "$@" >"$work/out" 2>&1 || status=$?
}

filler() {
  awk -v size="$1" 'BEGIN { for (i = 1; i < size; i++) printf "z"; printf "\n" }'
}

expect_ok() {
  label=$1
  shift
  run "$@"
  if [ "$status" -ne 0 ] || ! grep -q "^handoff-lint: ok, " "$work/out"; then
    fail "$label: expected ok, got $status: $(cat "$work/out")"
  fi
}

expect_problem() {
  label=$1
  pattern=$2
  shift 2
  run "$@"
  if [ "$status" -ne 1 ] || ! grep -q "$pattern" "$work/out"; then
    fail "$label: expected a problem matching '$pattern', got $status: $(cat "$work/out")"
  fi
}

{
  printf '## Goal\nWrite the login form for the admin area.\n\n## Decisions\n'
  filler 560
  printf '\n## State delta\nNothing half written.\n\n## Traps\nThe seed script drops tables.\n\n'
  printf '## Open questions\nUse a modal or a page? Page, say yes to accept.\n\n'
  printf '## Next steps\n1. Open the form component.\n2. Add the field.\n\n## Pointers\nplan.md Slice 2\n'
} >"$work/valid.md"
size=$(wc -c <"$work/valid.md" | tr -d ' ')
if [ "$size" -lt 500 ] || [ "$size" -gt 1000 ]; then
  fail "the valid sample is $size bytes, expected about 900"
fi
expect_ok "valid handoff" "$work/valid.md" "$work/empty.md"

{
  printf '# Title\n'
  filler 1300
  cat "$work/valid.md"
} >"$work/big.md"
expect_problem "size" "bytes, the cap is 2048" "$work/big.md" "$work/empty.md"
expect_ok "size with --external" --external "$work/big.md"

{
  printf '## Goal\nWrite the form.\n\n## Decisions\n'
  filler 650
  printf '\n## Next steps\n1. Open the form.\n'
} >"$work/decisions.md"
expect_problem "section cap" "section Decisions is" "$work/decisions.md" "$work/empty.md"

{
  printf '## Goal\nWrite the form.\n\n## Traps\nOne trap.\n\n## Decisions\nOne decision.\n\n## Next steps\n1. Open the form.\n'
} >"$work/order.md"
expect_problem "order" "heading ## Decisions is out of order" "$work/order.md" "$work/empty.md"

{
  printf '## Goal\nWrite the form.\n\n## Progress\nAll done.\n\n## Next steps\n1. Open the form.\n'
} >"$work/unknown.md"
expect_problem "unknown heading" "unknown heading ## Progress" "$work/unknown.md" "$work/empty.md"

printf '## Next steps\n1. Open the form.\n' >"$work/no-goal.md"
expect_problem "missing Goal" "missing required section ## Goal" "$work/no-goal.md" "$work/empty.md"

printf '## Goal\nWrite the form.\n' >"$work/no-steps.md"
expect_problem "missing Next steps" "missing required section ## Next steps" "$work/no-steps.md" "$work/empty.md"

printf '## Goal\nWrite the form.\n\n## Next steps\n1. One.\n2. Two.\n3. Three.\n4. Four.\n5. Five.\n' >"$work/steps.md"
expect_problem "five steps" "more than 4 items under Next steps" "$work/steps.md" "$work/empty.md"

printf '## Goal\nWrite the form.\n\n## State delta\nWork spans a1b2c3d..e4f5a6b only.\n\n## Next steps\n1. Open the form.\n' >"$work/range.md"
expect_ok "one range" "$work/range.md" "$work/empty.md"

printf '## Goal\nWrite the form.\n\n## State delta\nWork spans a1b2c3d..e4f5a6b only.\n\n## Next steps\n1. Revert deadbee1 first.\n' >"$work/extra-sha.md"
expect_problem "extra sha" "extra-sha.md:8: SHA deadbee1" "$work/extra-sha.md" "$work/empty.md"

printf '## Goal\nWrite the form.\n\n## Traps\nIssue 1234567 and the word facade.\n\n## Next steps\n1. Open the form.\n' >"$work/not-sha.md"
expect_ok "non-SHA tokens" "$work/not-sha.md" "$work/empty.md"

printf 'Always keep the retry delay short for every outgoing request today.\n' >"$work/rule.md"
printf '## Goal\nWrite the form.\n\n## Traps\nKeep the retry delay short for every outgoing request, said the rule.\n\n## Next steps\n1. Open the form.\n' >"$work/copy.md"
expect_problem "8-word copy" "copy.md:5: .*rule.md" "$work/copy.md" "$work/rule.md"

printf '## Goal\nWrite the form.\n\n## Traps\nKeep the retry delay short for every, said the rule.\n\n## Next steps\n1. Open the form.\n' >"$work/near-copy.md"
expect_ok "7-word overlap" "$work/near-copy.md" "$work/rule.md"

expect_ok "8-word copy with --external" --external "$work/copy.md" "$work/rule.md"

printf 'Never run a destructive command against the shared staging database again.\n' >"$HOME/rule.md"
mkdir -p "$HOME/.claude"
printf '@~/rule.md\n' >"$HOME/.claude/CLAUDE.md"
printf '## Goal\nWrite the form.\n\n## Traps\nNever run a destructive command against the shared staging database.\n\n## Next steps\n1. Open the form.\n' >"$work/default.md"
expect_problem "default references" "default.md:5: .*rule.md" "$work/default.md"

run "$work/missing.md"
if [ "$status" -ne 2 ]; then
  fail "an unreadable handoff should exit 2, got $status"
fi

if [ "$failures" -ne 0 ]; then
  exit 1
fi
echo "test-handoff-lint: ok"
