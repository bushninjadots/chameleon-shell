#!/usr/bin/env bash
# proc-list — safe TSV process table for ProcessService.qml (zero sh -c).
set -euo pipefail

mode="${1:-list}"
case "$mode" in
  self)
    ps -o ppid= -p $$ | tr -d '[:space:]'
    ;;
  list)
    ps -eo pid=,ppid=,pcpu=,pmem=,rss=,stat=,comm=,args= --sort=-pcpu \
      | awk 'BEGIN{OFS="\t"} NR<=150 { pid=$1; ppid=$2; cpu=$3; mem=$4; rss=$5; st=$6; comm=$7; $1=$2=$3=$4=$5=$6=$7=""; sub(/^[ \t]+/, ""); print pid, ppid, cpu, mem, rss, st, comm, $0 }'
    ;;
  kill)
    sig="${2:-TERM}"
    pid="${3:-0}"
    if [[ ! "$pid" =~ ^[1-9][0-9]{0,9}$ ]] || (( pid <= 1 || pid > 2147483647 || pid == PPID || pid == BASHPID )); then
      echo "Refusing unsafe PID" >&2
      exit 2
    fi
    case "$sig" in
      TERM|KILL) exec kill "-$sig" "$pid" ;;
      *) echo "Unsupported signal" >&2; exit 2 ;;
    esac
    ;;
  *)
    exit 1
    ;;
esac
