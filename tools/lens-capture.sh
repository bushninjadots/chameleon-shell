#!/usr/bin/env bash
# Chameleon · tools/lens-capture.sh [monitor] — freeze the focused output to a temp PNG and print its path.
# The Lens overlay draws this still; the crop is taken from it, so the shell's own overlay is never inside the shot.
set -euo pipefail
MON="${1:-}"
if [[ -z "$MON" ]]; then
    MON="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | .name' | head -n1)"
fi
F="$(mktemp -t chameleon-lens-screen.XXXXXX.png)"
if [[ -n "$MON" ]]; then grim -o "$MON" "$F"; else grim "$F"; fi
printf '%s\n' "$F"
