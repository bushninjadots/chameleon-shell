#!/usr/bin/env bash
# radio-remove.sh — the pirate radio (Systemma FM) left the shell on 2026-12-30. This stops the station that an earlier version
# installed for the current user, and deletes what it had downloaded (voices, ears, AI model: up to 3 GB). Your settings file stays.
#   radio-remove.sh         stop it and delete it
#   radio-remove.sh stop    only switch it off
#   radio-remove.sh size    how many bytes it takes on the disk
# Exit: 0 done (or nothing was there), 2 usage.
set -euo pipefail
data="${XDG_DATA_HOME:-$HOME/.local/share}"; app="$data/systemma-fm"; cache="${XDG_CACHE_HOME:-$HOME/.cache}/systemma-fm"
unit="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/systemma-fm.service"
serving="^$app/venv/bin/python -m systemma_fm serve"

stop_station() {
    if systemctl --user show-environment >/dev/null 2>&1; then
        systemctl --user disable --quiet systemma-fm.service 2>/dev/null || true
        systemctl --user stop systemma-fm.service 2>/dev/null || true
    fi
    pkill -TERM -u "$(id -u)" -f "$serving" 2>/dev/null || true
    for _ in {1..40}; do pgrep -u "$(id -u)" -f "$serving" >/dev/null || break; sleep 0.1; done
}

case "${1:-remove}" in
    size) { du -scB1 -- "$app" "$cache" 2>/dev/null || true; } | awk 'END { print $1 + 0 }' ;;
    stop) stop_station; echo "The radio is off." ;;
    remove)
        stop_station
        rm -f -- "$unit" "$HOME/.local/bin/systemma-fm" "$data/applications/systemma-fm.desktop" "$data/icons/hicolor/scalable/apps/systemma-fm.svg"
        rm -rf -- "$app" "$cache" "${XDG_STATE_HOME:-$HOME/.local/state}/systemma-fm"
        echo "The radio is off, and its files are gone." ;;
    *) sed -n '2,8s/^# \{0,1\}//p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
esac
