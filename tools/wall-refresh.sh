#!/usr/bin/env bash
# Refresh the wallpaper color index and thumbnail cache. Fail if either step fails.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DIR="${1:-$HOME/Pictures/Wallpapers}"

"$SCRIPT_DIR/wall-index.sh" "$DIR"
"$SCRIPT_DIR/wall-thumbs.sh" "$DIR"
echo "Wallpaper index & thumbnails updated"
