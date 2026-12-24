#!/usr/bin/env bash
# copy-image.sh — copy an image file to the Wayland clipboard as image/png (other formats are converted first).
# Usage: copy-image.sh <image>
set -euo pipefail

FILE="${1:-}"
[[ -n "$FILE" && -f "$FILE" ]] || { echo "Usage: $0 <image-file>" >&2; exit 2; }
command -v wl-copy >/dev/null 2>&1 || { echo "wl-copy not found" >&2; exit 1; }

if [[ "$(head -c 8 -- "$FILE" | od -An -tx1 | tr -d ' \n')" == 89504e470d0a1a0a ]]; then
  wl-copy --type image/png < "$FILE" >/dev/null 2>&1
  exit
fi
command -v magick >/dev/null 2>&1 || { echo "Copying this format needs ImageMagick (magick)." >&2; exit 1; }
TMP="$(mktemp --suffix=.png)"
trap 'rm -f "$TMP"' EXIT
magick "${FILE}[0]" -auto-orient "png:$TMP" 2>/dev/null || { echo "Could not read ${FILE##*/}." >&2; exit 1; }
wl-copy --type image/png < "$TMP" >/dev/null 2>&1
