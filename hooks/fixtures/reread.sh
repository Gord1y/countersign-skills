#!/bin/sh
set -eu

state=$1

write_bytes() {
  awk -v count="$2" 'BEGIN { for (i = 0; i < count; i++) printf "x"; printf "\n" }' >"$1"
}

case $state in
  big-file)
    write_bytes big.txt 3000
    ;;
  small-file)
    write_bytes small.txt 1500
    ;;
  *)
    echo "reread fixture: unknown state $state" >&2
    exit 1
    ;;
esac
