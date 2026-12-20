#!/usr/bin/env bash
# idle-settings.sh — SYS.CFG › SYSTEM › Screen & lock. Writes the idle timeouts into ~/.config/hypr/settings.json
# (the file hypr/backends/settings-backend.sh turns into hypridle.conf) and re-applies hypridle.
#   idle-settings.sh set <dim|lock|screen_off|suspend> <seconds>   (0 = never, at most 86400)
#   idle-settings.sh set suspend_on_ac <true|false>
# The first write fills in every idle key the file lacks with what hypridle runs today (suspend: never, it was turned
# off by hand on 2026-12-13): the backend's own default for a missing suspend is 900 s and would bring it back.
# Exit: 0 ok · 3 jq or the settings backend missing · 2 bad arguments · other failure.
set -uo pipefail
JSON="$HOME/.config/hypr/settings.json"
BACKEND="$HOME/.config/hypr/backends/settings-backend.sh"

command -v jq >/dev/null || { echo "[!] jq is missing (pacman -S jq)" >&2; exit 3; }
[[ -x $BACKEND ]] || { echo "[!] hypridle settings backend not found: $BACKEND" >&2; exit 3; }
[[ ${1:-} == set ]] || { echo "usage: idle-settings.sh set <dim|lock|screen_off|suspend|suspend_on_ac> <value>" >&2; exit 2; }
key="${2:-}" val="${3:-}"
case "$key" in
  dim|lock|screen_off|suspend)
    [[ $val =~ ^[0-9]{1,5}$ ]] && (( val <= 86400 )) || { echo "[!] $key: seconds 0-86400, got '$val'" >&2; exit 2; }
    jval="$val" ;;
  suspend_on_ac)
    [[ $val == true || $val == false ]] || { echo "[!] suspend_on_ac: true or false, got '$val'" >&2; exit 2; }
    jval="$val" ;;
  *) echo "[!] unknown idle setting '$key'" >&2; exit 2 ;;
esac

[[ -s $JSON ]] || echo '{}' > "$JSON"
tmp="$(mktemp "$JSON.XXXXXX")" || exit 1
if ! jq --arg k "$key" --argjson v "$jval" \
    '.idle = ({dim: 270, lock: 300, screen_off: 600, suspend: 0, suspend_on_ac: false} + (.idle // {}) + {($k): $v})' \
    "$JSON" > "$tmp"; then
  rm -f -- "$tmp"; echo "[!] could not update $JSON (is it valid JSON?)" >&2; exit 1
fi
mv -- "$tmp" "$JSON"
"$BACKEND" apply idle || { echo "[!] saved, but hypridle did not restart" >&2; exit 1; }
