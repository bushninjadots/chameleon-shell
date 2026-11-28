#!/usr/bin/env bash
set -u
STATE_DIR="$HOME/.local/state/chameleon"
case "${1:-}" in
  scan)
    DIR="${2:-$HOME/Pictures/Wallpapers}"
    find -L "$DIR" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) -printf '%T@\t%p\n' 2>/dev/null
    ;;
  init)
    command -v matugen >/dev/null 2>&1 && echo yes || echo no
    tr -d '\r\n' < "$STATE_DIR/wallpaper" 2>/dev/null || true
    echo
    tr -d '\r\n' < "$STATE_DIR/wallpaper-sort" 2>/dev/null || true
    echo
    ;;
  sort)
    mkdir -p "$STATE_DIR"
    printf '%s' "${2:-name}" > "$STATE_DIR/wallpaper-sort"
    ;;
  *)
    exit 2
    ;;
esac
