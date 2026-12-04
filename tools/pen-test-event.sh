#!/usr/bin/env bash
# pen-test-event — real test events for SYS.CFG's Events card (port of the pen.dev sandbox inspector's Events tab).
# Called with an argument array from modules/customizer/pen/PenEventsCard.qml, never through a shell string.
#   pen-test-event.sh notify normal|critical   one desktop notification through notify-send
#   pen-test-event.sh burst                    four notifications, 220 ms apart
#   pen-test-event.sh bento <shellDir>         toggle the Control Centre of the shell running from <shellDir>
# Exit: 0 ok, 2 bad arguments, 3 a required tool is missing.
set -euo pipefail

need() { command -v "$1" >/dev/null 2>&1 || { echo "[!] $1 not found (install $2)" >&2; exit 3; }; }

notify() {
    local urgency=$1 title=$2 body=$3
    need notify-send libnotify
    notify-send --app-name="SYS.CFG test" --urgency="$urgency" -- "$title" "$body"
}

case "${1:-}" in
    notify)
        case "${2:-normal}" in
            normal) notify normal "Test notification" "Fired from SYS.CFG > Events" ;;
            critical) notify critical "Battery critically low" "4% remaining - plug in now (test)" ;;
            *) echo "[!] urgency must be normal or critical" >&2; exit 2 ;;
        esac
        ;;
    burst)
        for i in 1 2 3 4; do
            notify normal "Burst $i of 4" "Stacked test notification"
            [ "$i" -lt 4 ] && sleep 0.22
        done
        ;;
    bento)
        dir=${2:-}
        [ -n "$dir" ] && [ -f "$dir/shell.qml" ] || { echo "[!] bento needs the shell directory" >&2; exit 2; }
        if command -v qs >/dev/null 2>&1; then q=qs; else need quickshell quickshell; q=quickshell; fi
        "$q" ipc -p "$dir" call chameleon bento ""
        ;;
    *)
        echo "usage: pen-test-event.sh notify normal|critical | burst | bento <shellDir>" >&2
        exit 2
        ;;
esac
