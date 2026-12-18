#!/usr/bin/env bash
# wall-matugen.sh IMG SCHEME [MODE] — run Matugen on the small cached thumbnail of IMG when available.
# Material colour extraction only needs a low-resolution sample; decoding a 40 MB 6K photo takes
# seconds and made every wallpaper apply wait for it. Prints ok | failed | unavailable.
set -u
IMG="${1:-}"
SCHEME="${2:-scheme-fidelity}"
MODE="${3:-dark}"   # light | dark
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=wall-thumb-lib.sh
source "$SCRIPT_DIR/wall-thumb-lib.sh"

[[ "$SCHEME" =~ ^scheme-[a-z-]+$ ]] || SCHEME=scheme-fidelity
[[ "$MODE" =~ ^(light|dark)$ ]] || MODE=dark
if ! command -v matugen >/dev/null 2>&1; then
    echo unavailable
    exit 0
fi
if [[ -z "$IMG" || ! -f "$IMG" ]]; then
    echo failed
    exit 0
fi
if thumb="$(wall_thumb_for "$IMG")"; then
    SRC="$thumb"
else
    SRC="$IMG"
fi
if matugen image "$SRC" --source-color-index 0 -m "$MODE" -t "$SCHEME" >/dev/null 2>&1; then
    echo ok
else
    echo failed
fi
