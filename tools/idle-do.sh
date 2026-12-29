#!/usr/bin/env bash
# Chameleon · tools/idle-do.sh dim|undim|screen-off|screen-on|suspend|wake — what hypridle does when nobody is there
# (the file it reads is written by idle-settings.sh).
#   dim          a screen with a backlight goes down to 10 %, any other gets a dark layer from the shell (modules/IdleDim.qml)
#   wake         undim and screen-on, for when hypridle ends before it could do them
#   suspend      only on battery, unless settings.json says .idle.suspend_on_ac
set -uo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
SYS="${CHAMELEON_SYS_CLASS:-/sys/class}"      # for tools/idle-check.mjs
MARK="${XDG_RUNTIME_DIR:-/tmp}/chameleon-idle-dim"
layer() { qs ipc -p "$ROOT" call idle dim "$1" >/dev/null 2>&1; }
dpms() {      # Hyprland takes Lua here when its configuration is Lua
    if [[ -f "$HOME/.config/hypr/hyprland.lua" ]]; then hyprctl dispatch "hl.dsp.dpms({ action = \"$1\" })"
    else hyprctl dispatch dpms "$1"; fi
}
case "${1:-}" in
    dim)
        now="" max=""
        if command -v brightnessctl >/dev/null && compgen -G "$SYS/backlight/*" >/dev/null; then IFS=, read -r _ _ now _ max < <(brightnessctl -m -c backlight 2>/dev/null); fi
        if [[ $now =~ ^[0-9]+$ && $max =~ ^[1-9][0-9]*$ ]]; then
            (( now * 10 > max )) || exit 0      # darker than that already
            printf '%s\n' "$now" > "$MARK" && brightnessctl -q -c backlight set 10%
        else layer true; fi ;;
    undim)
        if [[ -f "$MARK" ]]; then read -r now < "$MARK"; rm -f -- "$MARK"; [[ $now =~ ^[0-9]+$ ]] && brightnessctl -q -c backlight set "$now"
        else layer false; fi ;;
    screen-off) dpms off ;;
    screen-on) dpms on ;;
    wake) "$0" undim; dpms on ;;
    suspend)
        if [[ "$(jq -r '.idle.suspend_on_ac // false' "$HOME/.config/hypr/settings.json" 2>/dev/null)" != true ]]; then
            battery=0
            for f in "$SYS"/power_supply/*/; do
                [[ "$(cat "$f/type" 2>/dev/null)" == Battery && "$(cat "$f/scope" 2>/dev/null)" != Device && "$(cat "$f/status" 2>/dev/null)" == Discharging ]] && battery=1
            done
            (( battery )) || exit 0
        fi
        systemctl suspend ;;
    *) sed -n '2,6s/^# \{0,1\}//p' "$0" >&2; exit 2 ;;
esac
