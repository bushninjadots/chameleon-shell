#!/usr/bin/env bash
# night-light.sh — warm the screen through hyprsunset's IPC (services/NightLightService.qml).
#   night-light.sh on <kelvin>   |   night-light.sh off
# Exit 3 when hyprsunset is not running / installed (package: hyprsunset; Hyprland starts it with exec-once).
set -euo pipefail
command -v hyprctl >/dev/null 2>&1 || { echo "[!] hyprctl not found" >&2; exit 3; }
pgrep -x hyprsunset >/dev/null 2>&1 || { echo "[!] hyprsunset is not running — install hyprsunset and start it (exec-once)" >&2; exit 3; }
case "${1:-}" in
  on)
    k="${2:-4500}"
    [[ "$k" =~ ^[0-9]{4,5}$ ]] || { echo "[!] night-light: bad temperature $k" >&2; exit 2; }
    exec hyprctl hyprsunset temperature "$k" ;;
  off) exec hyprctl hyprsunset identity ;;
  *) echo "usage: night-light.sh on <kelvin> | off" >&2; exit 2 ;;
esac
