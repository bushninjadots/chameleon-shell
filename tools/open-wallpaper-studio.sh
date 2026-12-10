#!/usr/bin/env bash
set -euo pipefail

IMAGE="${1:?Usage: open-wallpaper-studio.sh IMAGE}"
ROOT="${CHAMELEON_ROOT:-${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/chameleon}"
IMAGE_URI="$(python3 -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).absolute().as_uri())' "$IMAGE")"
exec qs ipc -p "$ROOT" call chameleon wallStudioFile "$IMAGE_URI"
