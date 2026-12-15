#!/usr/bin/env bash
# wall-thumbs.sh [DIR] — wrapper around wall-thumbs.py (kept for the QML Process callers and wall-refresh.sh).
set -u
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
command -v magick >/dev/null 2>&1 || { echo "[!] WALL THUMBS // magick not found (install imagemagick)" >&2; exit 3; }
exec python3 "$SCRIPT_DIR/wall-thumbs.py" "$@"
