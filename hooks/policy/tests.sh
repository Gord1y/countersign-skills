#!/bin/sh
set -u
set -f
LC_ALL=C
export LC_ALL

newline='
'

gate_line() {
  tr -d '\r' <"$1" | awk '
    /^```/ { fence = !fence; next }
    fence { next }
    /^## / { in_gates = ($0 ~ /^## Gates[[:space:]]*$/); next }
    /^# / { in_gates = 0; next }
    in_gates && /^gate:[[:space:]]*[^[:space:]]/ { print "found"; exit }'
}

deny_full_suite() {
  printf 'tests denied: %s with no file or filter runs the full suite outside gate'"'"'s machine slots. Run gate, or name a test file or a -t filter.\n' "$1"
  exit 10
}

check_targets() {
  runner=$1
  shift
  skip_next=false
  for word in "$@"; do
    if [ "$skip_next" = true ]; then
      skip_next=false
      continue
    fi
    case $word in
      run | watch | --) ;;
      -t | --testNamePattern) return 0 ;;
      -t=* | -t?* | --testNamePattern=*) return 0 ;;
      --project | -c | --config) skip_next=true ;;
      -*) ;;
      *) return 0 ;;
    esac
  done
  deny_full_suite "$runner"
}

inspect_segment() {
  while [ $# -gt 0 ]; do
    case $1 in
      [A-Za-z_]*=*) shift ;;
      env | command | exec | time | nohup | '{' | '!' | then | do | else) shift ;;
      *) break ;;
    esac
  done
  [ $# -gt 0 ] || return 0
  case $1 in
    vitest | jest | */vitest | */jest)
      runner=$1
      shift
      check_targets "$runner" "$@"
      return 0
      ;;
    npx | bunx)
      [ $# -ge 2 ] || return 0
      case $2 in
        vitest | jest)
          runner="$1 $2"
          shift 2
          check_targets "$runner" "$@"
          ;;
      esac
      return 0
      ;;
    pnpm | npm | yarn | bun) ;;
    *) return 0 ;;
  esac
  manager=$1
  shift
  while [ $# -gt 0 ]; do
    case $1 in
      --filter | -F | -C | --dir | --prefix | --cwd | --workspace | -w)
        [ $# -ge 2 ] || return 0
        shift 2
        ;;
      -*) shift ;;
      exec | dlx | run) shift ;;
      *) break ;;
    esac
  done
  [ $# -gt 0 ] || return 0
  case $1 in
    test)
      shift
      check_targets "$manager test" "$@"
      ;;
    t)
      if [ "$manager" = npm ]; then
        shift
        check_targets "npm t" "$@"
      fi
      ;;
    vitest | jest)
      runner=$1
      shift
      check_targets "$manager $runner" "$@"
      ;;
  esac
}

event=$(cat)
kind=$(printf '%s' "$event" | jq -r '.event')
tool=$(printf '%s' "$event" | jq -r '.tool')
if [ "$kind" != pre_tool ] || [ "$tool" != shell ]; then
  exit 0
fi
cwd=$(printf '%s' "$event" | jq -r '.cwd')
command=$(printf '%s' "$event" | jq -r '.command | gsub("\\\\\n"; " ")')

top=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null) || exit 0
instruction_file=
if [ -e "$top/CLAUDE.md" ]; then
  instruction_file=$top/CLAUDE.md
elif [ -e "$top/AGENTS.md" ]; then
  instruction_file=$top/AGENTS.md
fi
[ -n "$instruction_file" ] || exit 0
[ -n "$(gate_line "$instruction_file")" ] || exit 0

segments=$(printf '%s\n' "$command" | tr ';&|' '\n\n\n')
remaining=$segments$newline
while [ -n "$remaining" ]; do
  segment=${remaining%%"$newline"*}
  remaining=${remaining#*"$newline"}
  segment=$(printf '%s' "$segment" | tr -d "\"'\\\\")
  set -- $segment
  inspect_segment "$@"
done

exit 0
