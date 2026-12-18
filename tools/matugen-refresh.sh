#!/usr/bin/env bash
# Serialize scheme-only refreshes with the wallpaper apply worker.
set -euo pipefail
img="${1:?image required}"
scheme="${2:?scheme required}"
mode="${3:-dark}"   # light | dark (theme.mode, resolved by services/Theme.qml)
[[ "$mode" =~ ^(light|dark)$ ]] || mode=dark
dir="$HOME/.local/state/chameleon"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=wall-thumb-lib.sh
source "$SCRIPT_DIR/wall-thumb-lib.sh"
mkdir -p "$dir"
exec 9>"$dir/.wallpaper.lock"
flock -w 30 9
[[ -f "$img" ]] || exit 2
if [[ -f "$dir/wallpaper" ]]; then
    [[ "$(cat "$dir/wallpaper")" == "$(readlink -f -- "$img")" ]] || exit 3
fi
# Matugen only needs a small sample: seed from the cached thumbnail when present (see wall-matugen.sh).
src="$img"
if thumb="$(wall_thumb_for "$img")"; then src="$thumb"; fi
exec matugen image "$src" --source-color-index 0 -m "$mode" -t "$scheme"
