#!/bin/sh
set -u
set -f

minimum_bytes=2000

event=$(cat)
field() {
  printf '%s' "$event" | jq -r "$1" 2>/dev/null
}

[ "$(field '.event + " " + .tool + " " + (.ranged | tostring)')" = "pre_tool read false" ] || exit 0
session=$(field '.session_id') || exit 0
agent=$(field '.agent_id') || exit 0
file=$(field '.read[0] // ""') || exit 0
[ -n "$session" ] && [ -n "$file" ] || exit 0
[ -f "$file" ] || exit 0

size=$(wc -c <"$file" 2>/dev/null | tr -d ' ') || exit 0
[ -n "$size" ] && [ "$size" -ge "$minimum_bytes" ] || exit 0

version=$(cksum <"$file" 2>/dev/null | tr ' ' '-') || exit 0
[ -n "$version" ] || exit 0

session_key=$(printf '%s %s' "$session" "$agent" | cksum | cut -d ' ' -f 1)
file_key=$(printf '%s' "$file" | cksum | cut -d ' ' -f 1)
folder=${TMPDIR:-/tmp}/countersign-reread/$session_key
record=$folder/$file_key

mkdir -p "$folder" 2>/dev/null || exit 0

recorded_version=
denied=0
if [ -f "$record" ]; then
  read -r recorded_version denied <"$record" || :
fi

if [ "$recorded_version" != "$version" ]; then
  printf '%s 0\n' "$version" >"$record"
  exit 0
fi

if [ "$denied" = 0 ]; then
  printf '%s 1\n' "$version" >"$record"
  printf 'reread denied: %s is unchanged since your full read earlier in this session. Use the content you have, or read a range with offset and limit. A repeat full read passes.\n' "$file"
  exit 10
fi

exit 0
