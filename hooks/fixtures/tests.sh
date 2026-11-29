#!/bin/sh
set -eu

state=$1

case $state in
  gate-line)
    printf '## Gates\n\ngate: true\n' >CLAUDE.md
    ;;
  no-gate-line)
    printf '## Gates\n\nRun the checks.\n' >CLAUDE.md
    ;;
  *)
    echo "tests fixture: unknown state $state" >&2
    exit 1
    ;;
esac
