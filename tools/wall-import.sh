#!/usr/bin/env bash
# Chameleon · tools/wall-import.sh — choose images via zenity, validate with ImageMagick, and copy into ~/Pictures/Wallpapers.
set -euo pipefail
WALL_DIR="${WALL_DIR:-$HOME/Pictures/Wallpapers}"
mkdir -p "$WALL_DIR"
command -v zenity >/dev/null 2>&1 || { echo "[!] wall-import: zenity not installed" >&2; exit 2; }

selection=$(zenity --file-selection --multiple --separator=$'\n' \
  --title="Import wallpapers" \
  --file-filter="Images | *.png *.jpg *.jpeg *.webp *.avif *.bmp *.PNG *.JPG *.JPEG *.WEBP *.AVIF *.BMP" 2>/dev/null || true)
[[ -n "$selection" ]] || exit 0

while IFS= read -r src; do
  [[ -f "$src" ]] || continue
  fmt=$(magick identify -format '%m\n' "$src" 2>/dev/null | head -n1 || true)
  case "${fmt^^}" in
    PNG|JPEG|WEBP|AVIF|BMP) ;;
    *) continue ;;
  esac
  frames=$(magick identify -format '%n\n' "$src" 2>/dev/null | sort -nr | head -n1 || true)
  if [[ "$frames" =~ ^[0-9]+$ ]] && (( frames > 1 )); then
    continue
  fi
  base="$(basename -- "$src")"
  stem="${base%.*}"
  ext="${base##*.}"
  dest="$WALL_DIR/$base"
  if [[ -e "$dest" ]] && [[ "$(readlink -f -- "$dest")" != "$(readlink -f -- "$src")" ]]; then
    n=2
    while [[ -e "$WALL_DIR/${stem}-${n}.${ext}" ]]; do ((n++)); done
    dest="$WALL_DIR/${stem}-${n}.${ext}"
  fi
  [[ "$(readlink -f -- "$dest")" == "$(readlink -f -- "$src")" ]] || cp -f -- "$src" "$dest"
  printf '%s\n' "$dest"
done <<<"$selection"
