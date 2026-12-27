#!/usr/bin/env bash
# Chameleon · tools/deck-press.sh COMBO WINDOW — press an app's own shortcut for you (Command Deck, Enter on a row of
# the app in front). COMBO is what the deck shows ("CTRL+SHIFT+T"), WINDOW a Hyprland address ("0x55…").
# Waits a moment so the deck has closed and the window has the keyboard again.
set -uo pipefail
COMBO="${1:-}"; WIN="${2:-}"
[[ "$WIN" =~ ^0x[0-9a-fA-F]+$ ]] || { echo "no window" >&2; exit 2; }
KEY="${COMBO##*+}"; MODS="${COMBO%"$KEY"}"; MODS="${MODS//+/ }"
[[ "$MODS" =~ ^((SUPER|CTRL|ALT|SHIFT)\ )*$ ]] || { echo "unknown keys: $COMBO" >&2; exit 2; }
declare -A NAME=([ENTER]=Return [ESCAPE]=Escape [TAB]=Tab [SPACE]=space [BACKSPACE]=BackSpace [DELETE]=Delete [LEFT]=Left [RIGHT]=Right [UP]=Up [DOWN]=Down
    [HOME]=Home [END]=End [PLUS]=plus ['/']=slash [',']=comma ['.']=period ['-']=minus ['=']=equal ['[']=bracketleft [']']=bracketright ['`']=grave ['\']=backslash [';']=semicolon ["'"]=apostrophe)
SYM="${NAME["${KEY:-none}"]:-$KEY}"
[[ "$SYM" =~ ^[A-Z0-9]$ ]] && SYM="${SYM,,}"
[[ "$SYM" =~ ^[A-Za-z0-9_]+$ ]] || { echo "unknown key: $KEY" >&2; exit 2; }
command -v hyprctl >/dev/null 2>&1 || { echo "hyprctl missing (hyprland)" >&2; exit 3; }
sleep 0.15
OUT="$(hyprctl eval "hl.dispatch(hl.dsp.send_shortcut({ mods = \"${MODS% }\", key = \"$SYM\", window = \"address:$WIN\" }))" 2>&1)" || { echo "$OUT" >&2; exit 4; }
