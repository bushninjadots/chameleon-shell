#!/usr/bin/env bash
# Chameleon Shell — screenshot capture helper (grim + slurp + wl-copy).
# Usage: screenshot.sh [region|window|screen]
# Saves PNG to ~/Pictures/Screenshots, copies image to Wayland clipboard, prints saved file path.
set -euo pipefail

MODE="${1:-region}"
OUT_DIR="${CHAMELEON_SCREENSHOT_DIR:-$HOME/Pictures/Screenshots}"
mkdir -p "$OUT_DIR"
FILE="$OUT_DIR/screenshot-$(date +%Y-%m-%d_%H-%M-%S).png"

case "$MODE" in
    region)
        # slurp waits for stdin EOF before mapping its overlay: never give it an open pipe
        GEOM="$(slurp -b 11121499 -c ff4d29ff -s 11121422 -w 1 </dev/null 2>/dev/null || true)"
        [[ -z "$GEOM" ]] && exit 1
        grim -g "$GEOM" "$FILE"
        ;;
    window)
        GEOM="$(hyprctl activewindow -j 2>/dev/null | jq -r 'if .at and .size and (.size[0] > 0) then "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])" else "" end')"
        [[ -z "$GEOM" ]] && exit 1
        grim -g "$GEOM" "$FILE"
        ;;
    screen|output|full)
        MON="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n1)"
        if [[ -n "$MON" ]]; then
            grim -o "$MON" "$FILE"
        else
            grim "$FILE"
        fi
        ;;
    *)
        echo "Usage: $0 [region|window|screen]" >&2
        exit 2
        ;;
esac

if [[ ! -s "$FILE" ]]; then
    rm -f "$FILE"
    exit 1
fi

wl-copy --type image/png < "$FILE" 2>/dev/null || true
printf '%s\n' "$FILE"
