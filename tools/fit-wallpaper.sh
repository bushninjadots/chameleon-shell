#!/usr/bin/env bash
# Create a screen-sized wallpaper with a blurred cover behind the full, sharp image.
set -euo pipefail

if [[ $# -ne 3 ]]; then
  echo "Usage: fit-wallpaper.sh <input-image> <output-image> <width>x<height>" >&2
  exit 2
fi

IMG="$1"
OUT="$2"
SIZE="$3"
[[ -f "$IMG" ]] || { echo "Missing input image: $IMG" >&2; exit 1; }
[[ "$SIZE" =~ ^([1-9][0-9]*)x([1-9][0-9]*)$ ]] || { echo "Invalid canvas size: $SIZE" >&2; exit 2; }
command -v magick >/dev/null 2>&1 || { echo "ImageMagick (magick) is required" >&2; exit 1; }

mkdir -p "$(dirname -- "$OUT")"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

magick "$IMG[0]" -auto-orient -resize "${SIZE}^" -gravity center -extent "$SIZE" \
  -blur 0x36 -modulate 70,100,100 "$TMP/backdrop.jpg"
magick "$IMG[0]" -auto-orient -resize "$SIZE" -gravity center -background none -extent "$SIZE" \
  "$TMP/foreground.png"
magick "$TMP/backdrop.jpg" "$TMP/foreground.png" -compose over -composite "$OUT"
printf 'Created screen-sized wallpaper %s (%s)\n' "$OUT" "$SIZE"
