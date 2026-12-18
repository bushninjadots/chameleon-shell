#!/usr/bin/env bash
# proc-list — safe TSV process table for ProcessService.qml (zero sh -c).
#   list           one table   watch SECS   a table every SECS, each ended by a "." line   kill SIG PID ID
set -euo pipefail

mode="${1:-list}"
case "$mode" in
  self)
    ps -o ppid= -p $$ | tr -d '[:space:]'
    ;;
  list)
    exec python3 -I "$(dirname -- "$0")/proc-identity.py" list
    ;;
  watch)
    exec python3 -I "$(dirname -- "$0")/proc-identity.py" watch "${2:-2}"
    ;;
  kill)
    sig="${2:-TERM}"
    pid="${3:-0}"
    if [[ ! "$pid" =~ ^[1-9][0-9]{0,9}$ ]] || (( pid <= 1 || pid > 2147483647 || pid == PPID || pid == BASHPID )); then
      echo "Refusing unsafe PID" >&2
      exit 2
    fi
    case "$sig" in
      TERM|KILL) exec python3 -I "$(dirname -- "$0")/proc-identity.py" kill "$sig" "$pid" "${4:-}" ;;
      *) echo "Unsupported signal" >&2; exit 2 ;;
    esac
    ;;
  *)
    exit 1
    ;;
esac
