#!/usr/bin/env bash
# Chameleon · tools/deck-help.sh NAME — help text for one program, for the Command Deck inspector.
# Cached tldr page first (tldr --raw), else the first 60 lines of NAME --help. Cache: ~/.cache/chameleon/deck-help.
set -uo pipefail
NAME="${1:-}"
[[ "$NAME" =~ ^[A-Za-z0-9._+-]+$ ]] || { echo "no help: unsafe name"; exit 2; }
DIR="${XDG_CACHE_HOME:-$HOME/.cache}/chameleon/deck-help"
mkdir -p "$DIR"
fresh() { [[ -s "$1" && $(( $(date +%s) - $(stat -c %Y "$1") )) -lt $2 ]]; }
# tldr pages are cached 14 days; --help output only 1 day, so a tldr page installed later wins quickly
fresh "$DIR/$NAME.tldr" 1209600 && { cat "$DIR/$NAME.tldr"; exit 0; }
if command -v tldr >/dev/null 2>&1; then
  OUT="$(timeout 4 tldr --quiet --raw "$NAME" 2>/dev/null)" || OUT=""
  [[ -n "$OUT" ]] && { printf '%s\n' "$OUT" | tee "$DIR/$NAME.tldr"; exit 0; }
fi
fresh "$DIR/$NAME.help" 86400 && { cat "$DIR/$NAME.help"; exit 0; }
OUT=""
command -v "$NAME" >/dev/null 2>&1 && OUT="$(timeout 3 "$NAME" --help 2>&1 </dev/null | head -n 60)"
[[ -z "$OUT" ]] && { echo "No help found for $NAME."; exit 1; }
printf '%s\n' "$OUT" | tee "$DIR/$NAME.help"
