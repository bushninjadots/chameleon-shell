#!/usr/bin/env bash
# Chameleon · tools/deck-bind.sh DESCRIPTION — run one Hyprland keybind by its description (Command Deck, Enter on
# a KEYS row). Calls chameleon_run_bind() from ~/.config/hypr/hyprland.lua through hyprctl eval. The description
# travels inside a Lua long string, so quotes in it are harmless; one that could close the string is refused.
# Waits a moment so the deck has closed and the focused window is the user's, not the deck.
set -uo pipefail
DESC="${1:-}"
[[ -n "$DESC" ]] || { echo "no description" >&2; exit 2; }
[[ "$DESC" != *"]==]"* && "$DESC" != *$'\n'* ]] || { echo "unsafe description" >&2; exit 2; }
command -v hyprctl >/dev/null 2>&1 || { echo "hyprctl missing (hyprland)" >&2; exit 3; }
sleep 0.15
OUT="$(hyprctl eval "chameleon_run_bind([==[$DESC]==])" 2>&1)" || { echo "$OUT" >&2; exit 4; }
