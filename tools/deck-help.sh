#!/usr/bin/env bash
# Chameleon · tools/deck-help.sh NAME [ask|auto|peek] — help text for one program, for the Command Deck inspector.
#   ask   the Help button: cached tldr page (tldr --raw), else the first 60 lines of NAME --help; says so when there is none
#   auto  a listed command was selected: the same, but silent when there is none
#   peek  something else was selected: tldr or an earlier answer only, never starts the program
# A script that never mentions help would ignore --help and do its real work, so it is never started: its opening
# comment is shown instead. Cache: ~/.cache/chameleon/deck-help.
set -uo pipefail
NAME="${1:-}"; HOW="${2:-ask}"
[[ "$NAME" =~ ^[A-Za-z0-9._+-]+$ ]] || { [[ $HOW == ask ]] && echo "No help for this one."; exit 2; }
DIR="${XDG_CACHE_HOME:-$HOME/.cache}/chameleon/deck-help"
mkdir -p "$DIR"
none() { [[ $HOW == ask ]] && echo "No help found for $NAME."; exit 1; }
fresh() { [[ -s "$1" && $(( $(date +%s) - $(stat -c %Y "$1") )) -lt $2 ]]; }

PATH="$PATH:$HOME/.local/bin:$HOME/.cargo/bin"   # the deck lists these even when the shell starts without them
BIN="$(type -P -- "$NAME")"
[[ -z "$BIN" && -x "$(dirname "$0")/$NAME" ]] && BIN="$(dirname "$0")/$NAME"   # Chameleon's own tools are not on PATH
if [[ -n "$BIN" ]]; then
  FIRST="$(head -c 200 -- "$BIN" 2>/dev/null | tr -d '\0' | head -n 1)"
  # uv and pipx launchers are scripts too, but hand --help on to their program
  if [[ "$FIRST" == '#!'* && ! "$FIRST" =~ /(uv/tools|pipx/venvs)/ ]] \
     && ! grep -qE -e '--help|argparse|optparse|docopt|import (click|typer)|from (click|typer)' -- "$BIN"; then
    # the comment block at the top, without the #! line and the comment marks
    ABOUT="$(sed -n '2,40{/^[[:space:]]*\(#\|\/\/\)/!q;s/^[[:space:]]*\(#\|\/\/\)[[:space:]]\{0,1\}//;p}' "$BIN")"
    [[ -n "${ABOUT//[[:space:]]/}" ]] && { printf '%s\n' "$ABOUT"; exit 0; }
    [[ $HOW == ask ]] && echo "This script has no help. Chameleon did not start it to look for some."
    exit 1
  fi
fi

# tldr pages are cached 14 days; --help output only 1 day, so a tldr page installed later wins quickly
fresh "$DIR/$NAME.tldr" 1209600 && { cat "$DIR/$NAME.tldr"; exit 0; }
if command -v tldr >/dev/null 2>&1; then
  OUT="$(timeout 4 tldr --quiet --raw "$NAME" 2>/dev/null)" || OUT=""
  [[ -n "$OUT" ]] && { printf '%s\n' "$OUT" | tee "$DIR/$NAME.tldr"; exit 0; }
fi
fresh "$DIR/$NAME.help" 86400 && { cat "$DIR/$NAME.help"; exit 0; }
[[ $HOW == peek || -z "$BIN" ]] && none
OUT="$(timeout 3 "$BIN" --help 2>&1 </dev/null | head -n 60)"
[[ -z "$OUT" ]] && none
printf '%s\n' "$OUT" | tee "$DIR/$NAME.help"
