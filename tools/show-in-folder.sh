#!/usr/bin/env bash
# show-in-folder.sh <file> — open the file manager with the file selected, or just its folder when it can't select.
set -uo pipefail
FILE="${1:?}"
[[ -e "$FILE" ]] || { echo "That file is not there any more." >&2; exit 2; }
URI="$(python3 -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).absolute().as_uri())' "$FILE")"
if command -v busctl >/dev/null 2>&1 && busctl --user --timeout=5 call org.freedesktop.FileManager1 /org/freedesktop/FileManager1 \
  org.freedesktop.FileManager1 ShowItems ass 1 "$URI" "" >/dev/null 2>&1; then exit 0; fi
command -v xdg-open >/dev/null 2>&1 || { echo "No file manager found." >&2; exit 1; }
"$(dirname -- "$0")/app-run.sh" xdg-open "$(dirname -- "$FILE")" >/dev/null 2>&1 || { echo "Could not open the folder." >&2; exit 1; }
