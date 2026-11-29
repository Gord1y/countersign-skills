#!/bin/sh
set -eu

root=$(cd "$(dirname "$0")/.." && pwd -P)
hook=$root/bin/session-state
work=$(mktemp -d "${TMPDIR:-/tmp}/test-session-state.XXXXXX")
trap 'rm -rf "$work"' EXIT
work=$(cd "$work" && pwd -P)
failures=0
mkdir "$work/tmp"
export TMPDIR=$work/tmp

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
export GIT_CEILING_DIRECTORIES=$work

fail() {
  echo "test-session-state: $1" >&2
  failures=$((failures + 1))
}

run_hook() {
  jq -nc --arg cwd "$1" --arg source "$2" --arg session "${3:-s1}" '{session_id: $session, cwd: $cwd, source: $source}' | "$hook"
}

reread_folder() {
  key=$(printf '%s %s' "$1" "$2" | cksum | cut -d ' ' -f 1)
  echo "$TMPDIR/countersign-reread/$key"
}

plain=$work/plain
mkdir "$plain"
[ -z "$(run_hook "$plain" startup)" ] || fail "outside a git work tree the hook printed something"

clean=$work/clean
mkdir "$clean"
git -C "$clean" init -q -b main
git -C "$clean" commit -q --allow-empty -m first
clean_out=$(run_hook "$clean" startup)
case $clean_out in
  "Git state at session start:"*"branch: main"*"staged 0, unstaged 0, untracked 0"*"worktrees 1"*"stashes 0"*) ;;
  *) fail "a clean repo did not print the branch line and zero counts: $clean_out" ;;
esac
case $clean_out in
  *paths:*) fail "a clean repo printed a paths line: $clean_out" ;;
esac

busy=$work/busy
mkdir "$busy"
git -C "$busy" init -q -b main
git -C "$busy" commit -q --allow-empty -m first
for n in 1 2; do
  echo "change $n" >"$busy/tracked-$n.txt"
  git -C "$busy" add "tracked-$n.txt"
  git -C "$busy" stash push -q -m "stash $n"
done
for n in 1 2 3; do
  git -C "$busy" worktree add -q -b "branch-$n" "$work/busy-worktree-$n"
done
n=1
while [ "$n" -le 30 ]; do
  : >"$busy/an-untracked-file-with-a-long-name-$n.txt"
  n=$((n + 1))
done
busy_out=$(run_hook "$busy" startup)
busy_bytes=$(printf '%s' "$busy_out" | wc -c | tr -d ' ')
[ "$busy_bytes" -lt 600 ] || fail "a busy repo printed $busy_bytes bytes, not under 600: $busy_out"
case $busy_out in
  *"untracked 30"*) ;;
  *) fail "the untracked count is missing: $busy_out" ;;
esac
case $busy_out in
  *"worktrees 4:"*"and 1 more"*) ;;
  *) fail "the worktree count or its truncation is missing: $busy_out" ;;
esac
case $busy_out in
  *"stashes 2"*) ;;
  *) fail "the stash count is missing: $busy_out" ;;
esac
case $busy_out in
  *"and 25 more"*) ;;
  *) fail "the path list was not truncated with and N more: $busy_out" ;;
esac

main_folder=$(reread_folder s1 "")
other_folder=$(reread_folder s2 "")
mkdir -p "$main_folder" "$other_folder"
: >"$main_folder/record"
: >"$other_folder/record"
run_hook "$busy" startup s1 >/dev/null
[ -d "$main_folder" ] || fail "a startup session removed its re-read folder"
run_hook "$busy" compact s1 >/dev/null
[ ! -e "$main_folder" ] || fail "compact left the session's re-read folder"
[ -d "$other_folder" ] || fail "compact removed another session's re-read folder"
mkdir -p "$main_folder"
run_hook "$plain" clear s1 >/dev/null
[ ! -e "$main_folder" ] || fail "clear outside git left the session's re-read folder"
[ -d "$other_folder" ] || fail "clear removed another session's re-read folder"

if [ "$failures" -ne 0 ]; then
  echo "test-session-state: $failures failure(s)" >&2
  exit 1
fi
echo "test-session-state: ok"
