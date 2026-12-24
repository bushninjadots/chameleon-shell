#!/usr/bin/env bash
# trash-image.sh — move one image to the desktop's trash, where the file manager can bring it back. Never deletes.
# Usage: trash-image.sh <image>
set -uo pipefail

FILE="${1:-}"
[[ -n "$FILE" && -f "$FILE" ]] || { echo "That file is not there any more." >&2; exit 2; }
command -v gio >/dev/null 2>&1 || { echo "Moving to the trash needs gio (glib2)." >&2; exit 1; }
gio trash -- "$FILE" >/dev/null 2>&1 || { echo "Could not move ${FILE##*/} to the trash." >&2; exit 1; }
