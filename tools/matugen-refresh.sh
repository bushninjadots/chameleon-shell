#!/usr/bin/env bash
# Serialize scheme-only refreshes with the wallpaper apply worker.
set -euo pipefail
img="${1:?image required}"
scheme="${2:?scheme required}"
dir="$HOME/.local/state/chameleon"
mkdir -p "$dir"
exec 9>"$dir/.wallpaper.lock"
flock -w 30 9
[[ -f "$img" ]] || exit 2
if [[ -f "$dir/wallpaper" ]]; then
    [[ "$(cat "$dir/wallpaper")" == "$(readlink -f -- "$img")" ]] || exit 3
fi
exec matugen image "$img" --source-color-index 0 -m dark -t "$scheme"
