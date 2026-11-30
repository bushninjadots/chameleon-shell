#!/usr/bin/env bash
set -euo pipefail
IMG="$1"
SCHEME="${2:-scheme-tonal-spot}"
RUN_MATUGEN="${3:-0}"
STATE_DIR="$HOME/.local/state/chameleon"

case "${IMG,,}" in
  *.gif|*.apng|*.mp4|*.m4v|*.webm|*.mkv|*.mov|*.avi|*.ogv|*.wmv|*.flv)
    echo "[!] apply-wallpaper: animated images and video are not supported" >&2
    exit 2
    ;;
esac

awww img "$IMG" --transition-type wipe --transition-angle 30 --transition-duration 0.7 --transition-fps 60
mkdir -p "$STATE_DIR"
printf '%s' "$IMG" > "$STATE_DIR/wallpaper"

if [[ "$RUN_MATUGEN" == "1" ]] && command -v matugen >/dev/null 2>&1; then
  matugen image "$IMG" --source-color-index 0 -m dark -t "$SCHEME" >/dev/null 2>&1 || true
fi
