#!/usr/bin/env bash
# sound.sh lock|unlock — the short sound of the lock screen (tools/lock.sh, lock/shell.qml). Made by tools/make-sounds.py.
# Off with Settings › System › Screen & lock, or in ~/.config/hypr/settings.json: sounds.lock or sounds.enabled false;
# sounds.volume is a percentage (50). Somebody's own ~/.config/hypr/scripts/sound.sh plays its own sounds instead.
set -u
OWN="$HOME/.config/hypr/scripts/sound.sh"
[[ -x "$OWN" ]] && exec "$OWN" "$@"
[[ "${1:-}" == lock || "${1:-}" == unlock ]] || { echo "usage: sound.sh lock|unlock" >&2; exit 2; }
command -v pw-play >/dev/null || exit 0
wav="$(dirname "$(readlink -f "$0")")/../lock/sounds/$1.wav"
vol="$(jq -r 'if .sounds.enabled == false or .sounds.lock == false then "off" else (.sounds.volume // 50 | tonumber? // 50 | [[., 0] | max, 100] | min / 100) end' \
  "$HOME/.config/hypr/settings.json" 2>/dev/null)"
[[ "$vol" == off ]] && exit 0
exec timeout 5 pw-play --volume "${vol:-0.5}" "$wav" >/dev/null 2>&1
