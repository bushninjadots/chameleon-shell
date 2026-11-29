#!/usr/bin/env bash
# Chameleon · tools/record.sh start [screen|region] | stop | status — screen recording with gpu-screen-recorder.
# status prints one line: "rec <startEpoch> <file>" | "idle" | "missing". stop prints the saved file.
# State: $XDG_RUNTIME_DIR/chameleon-record ("epoch<TAB>file") while recording.
set -uo pipefail
STATE="${XDG_RUNTIME_DIR:-/tmp}/chameleon-record"
DIR="${CHAMELEON_RECORD_DIR:-$(xdg-user-dir VIDEOS 2>/dev/null || echo "$HOME/Videos")/Recordings}"
have() { command -v gpu-screen-recorder >/dev/null 2>&1; }
alive() { [[ -f "$STATE" ]] && pgrep -x gpu-screen-reco >/dev/null 2>&1; }
case "${1:-status}" in
  status)
    if ! have; then echo missing
    elif alive; then printf 'rec %s\n' "$(tr '\t' ' ' <"$STATE")"
    else rm -f "$STATE"; echo idle; fi ;;
  start)
    have || { echo "NO RECORDER: install gpu-screen-recorder" >&2; exit 3; }
    alive && exit 0
    mkdir -p "$DIR"; FILE="$DIR/rec-$(date +%Y-%m-%d_%H-%M-%S).mp4"
    if [[ "${2:-screen}" == region ]]; then
      G="$(slurp -f '%wx%h+%x+%y' 2>/dev/null)" || exit 1
      TARGET=(-w region -region "$G")
    else
      MON="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | .name' | head -n1)"
      TARGET=(-w "${MON:-screen}")
    fi
    setsid -f gpu-screen-recorder "${TARGET[@]}" -f 60 -a default_output -o "$FILE" >/dev/null 2>&1
    printf '%s\t%s\n' "$(date +%s)" "$FILE" >"$STATE"
    echo "$FILE" ;;
  stop)
    alive || { rm -f "$STATE"; exit 1; }
    FILE="$(cut -f2 "$STATE")"
    pkill -INT -x gpu-screen-reco
    for _ in $(seq 50); do pgrep -x gpu-screen-reco >/dev/null || break; sleep 0.1; done
    rm -f "$STATE"; echo "$FILE" ;;
  *) echo "usage: record.sh start [screen|region] | stop | status" >&2; exit 2 ;;
esac
