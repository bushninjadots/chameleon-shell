#!/usr/bin/env bash
# display-ctl — Hyprland monitor inventory & safe multi-monitor keyword apply (DisplayService.qml).
set -euo pipefail

cmd="${1:-list}"
shift || true
case "$cmd" in
  list)
    hyprctl monitors all -j 2>/dev/null || echo '[]'
    ;;
  apply)
    for spec in "$@"; do
      [ -n "$spec" ] || continue
      hyprctl keyword monitor "$spec" >/dev/null
    done
    ;;
  *)
    exit 1
    ;;
esac
