#!/usr/bin/env bash
# copy-image.sh — copy a PNG image file to the Wayland clipboard as image/png.
# Usage: copy-image.sh <path-to-png>
set -euo pipefail

FILE="${1:-}"
[[ -n "$FILE" && -f "$FILE" ]] || { echo "Usage: $0 <image-file>" >&2; exit 2; }
command -v wl-copy >/dev/null 2>&1 || { echo "wl-copy not found" >&2; exit 1; }

wl-copy --type image/png < "$FILE" >/dev/null 2>&1
