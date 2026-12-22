#!/usr/bin/env bash
# display-ctl — Hyprland monitor inventory & safe multi-monitor apply (DisplayService.qml).
set -euo pipefail

cmd="${1:-list}"
shift || true
case "$cmd" in
  list)
    hyprctl monitors all -j 2>/dev/null || echo '[]'
    ;;
  apply)
    # specs from DisplayParse.js: NAME,disable | NAME,MODE,POS,SCALE[,mirror,NAME]. Hyprland's Lua config has no
    # `keyword`, so each becomes an hl.monitor() call; every field is matched first because it ends up in Lua source.
    name='[A-Za-z0-9_.:-]+' lua=''
    for spec in "$@"; do
      [ -n "$spec" ] || continue
      if [[ $spec =~ ^($name),disable$ ]]; then
        lua+="hl.monitor({ output = \"${BASH_REMATCH[1]}\", disabled = true }) "
      elif [[ $spec =~ ^($name),(preferred|[0-9]+x[0-9]+@[0-9.]+),(auto|-?[0-9]+x-?[0-9]+),([0-9.]+)(,mirror,($name))?$ ]]; then
        # hl.monitor() starts from the output's existing rule, so mirror is always named: "" ends an earlier mirror
        lua+="hl.monitor({ output = \"${BASH_REMATCH[1]}\", mode = \"${BASH_REMATCH[2]}\", position = \"${BASH_REMATCH[3]}\", scale = ${BASH_REMATCH[4]}, disabled = false, mirror = \"${BASH_REMATCH[6]}\" }) "
      else
        echo "display-ctl: bad monitor spec: $spec" >&2
        exit 2
      fi
    done
    [ -n "$lua" ] || exit 0
    if ! out=$(hyprctl eval "$lua" 2>&1) || [[ $out == error* ]]; then
      echo "Hyprland refused the display change: $out" >&2
      exit 1
    fi
    ;;
  *)
    exit 1
    ;;
esac
