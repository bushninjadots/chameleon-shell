#!/usr/bin/env bash
# Chameleon Shell — screenshot capture helper (grim + slurp + wl-copy).
# Usage: screenshot.sh [region|window|screen] [where]
# Saves PNG to ~/Pictures/Screenshots, copies image to Wayland clipboard, prints saved file path.
# With "where" a second line says what was taken: "x,y wxh" in the layout's coordinates, or "screen NAME".
set -euo pipefail

MODE="${1:-region}"
OUT_DIR="${CHAMELEON_SCREENSHOT_DIR:-$HOME/Pictures/Screenshots}"
umask 077
ARGS=()
WHERE=""

case "$MODE" in
    region)
        # slurp waits for stdin EOF before mapping its overlay: never give it an open pipe
        GEOM="$(slurp -b 11121499 -c ff4d29ff -s 11121422 -w 1 </dev/null 2>/dev/null || true)"
        [[ -z "$GEOM" ]] && exit 1
        ARGS=(-g "$GEOM"); WHERE="$GEOM"
        ;;
    window)
        GEOM="$(hyprctl activewindow -j 2>/dev/null | jq -r 'if .at and .size and (.size[0] > 0) then "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])" else "" end')"
        [[ -z "$GEOM" ]] && exit 1
        ARGS=(-g "$GEOM"); WHERE="$GEOM"
        ;;
    screen|output|full)
        MON="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n1)"
        if [[ -n "$MON" ]]; then ARGS=(-o "$MON"); WHERE="screen $MON"; fi
        ;;
    *)
        echo "Usage: $0 [region|window|screen] [where]" >&2
        exit 2
        ;;
esac

mkdir -p -- "$OUT_DIR"
FILE="$(mktemp -- "$OUT_DIR/screenshot-$(date +%Y-%m-%d_%H-%M-%S)-XXXXXX.png")"
trap 'rm -f -- "$FILE"' EXIT
grim "${ARGS[@]}" "$FILE"
[[ -s "$FILE" ]] || exit 1
trap - EXIT

wl-copy --type image/png < "$FILE" >/dev/null 2>&1 || true
printf '%s\n' "$FILE"
if [[ "${2:-}" == where ]]; then printf '%s\n' "$WHERE"; fi
