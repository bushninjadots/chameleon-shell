#!/usr/bin/env bash
# Chameleon · tools/record.sh start [screen|region] [--no-sound] [--mic] [--no-cursor] [--fps N] | stop | status — screen recording with gpu-screen-recorder.
# status prints one line: "rec <startEpoch> <file>" | "idle" | "missing". stop prints the saved file.
# State: $XDG_RUNTIME_DIR/chameleon-record (epoch, file, PID, process start time).
set -uo pipefail
STATE="${XDG_RUNTIME_DIR:-/tmp}/chameleon-record"
DIR="${CHAMELEON_RECORD_DIR:-$(xdg-user-dir VIDEOS 2>/dev/null || echo "$HOME/Videos")/Recordings}"
exec 9>"$STATE.lock" || exit 2
flock -x 9 || exit 2
have() { command -v gpu-screen-recorder >/dev/null 2>&1; }
process_start() {
  local stat fields
  IFS= read -r stat 2>/dev/null <"/proc/$1/stat" || return 1
  read -ra fields <<< "${stat##*) }"
  [[ ${fields[0]} != Z && ${fields[0]} != X ]] || return 1
  printf '%s\n' "${fields[19]}"
}
alive() { [[ $PID =~ ^[1-9][0-9]*$ && -n $START && $(process_start "$PID") == "$START" ]]; }
if [[ -f $STATE ]]; then
  IFS=$'\t' read -r EPOCH FILE PID START <"$STATE"
  # Older state files have no PID. Only adopt a recorder launched for this exact output.
  if [[ -z $PID && -n $FILE ]]; then
    for candidate in $(pgrep -x gpu-screen-reco); do
      mapfile -d '' -t args 2>/dev/null <"/proc/$candidate/cmdline" || continue
      if [[ ${#args[@]} -ge 3 && ${args[-2]} == -o && ${args[-1]} == "$FILE" ]]; then
        [[ -z $PID ]] || { PID=; break; }
        PID=$candidate
      fi
    done
    [[ -z $PID ]] || START=$(process_start "$PID")
  fi
fi
PID=${PID:-} START=${START:-}
case "${1:-status}" in
  status)
    if ! have; then echo missing
    elif alive; then printf 'rec %s %s\n' "$EPOCH" "$FILE"
    else rm -f "$STATE"; echo idle; fi ;;
  start)
    have || { echo "NO RECORDER: install gpu-screen-recorder" >&2; exit 3; }
    if alive; then printf '%s\n' "$FILE"; exit 0; fi
    rm -f "$STATE"
    mkdir -p "$DIR" || exit 2
    FILE="$DIR/rec-$(date +%Y-%m-%d_%H-%M-%S-%N).mp4"
    MODE="${2:-screen}" SOUND=1 MIC=0 CURSOR=yes FPS=60
    shift; [[ $# -eq 0 ]] || shift
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --no-sound) SOUND=0 ;;
        --mic) MIC=1 ;;
        --no-cursor) CURSOR=no ;;
        --fps) shift; FPS="${1:-}"; [[ $FPS =~ ^[1-9][0-9]{0,2}$ ]] || { echo "bad --fps" >&2; exit 2; } ;;
        *) echo "unknown option: $1" >&2; exit 2 ;;
      esac
      shift
    done
    # both at once go into one track, so every player plays them together
    AUDIO=()
    case "$SOUND$MIC" in
      11) AUDIO=(-a "default_output|default_input") ;;
      10) AUDIO=(-a default_output) ;;
      01) AUDIO=(-a default_input) ;;
    esac
    if [[ "$MODE" == region ]]; then
      # slurp waits for stdin EOF before mapping its overlay: never give it an open pipe
      G="$(slurp -f '%wx%h+%x+%y' </dev/null 2>/dev/null)" || exit 1
      TARGET=(-w region -region "$G")
    else
      MON="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | .name' | head -n1)"
      TARGET=(-w "${MON:-screen}")
    fi
    # Reset the SIGINT disposition inherited by an asynchronous Bash command.
    env --default-signal=INT setsid gpu-screen-recorder "${TARGET[@]}" -f "$FPS" -cursor "$CURSOR" "${AUDIO[@]}" -o "$FILE" </dev/null >/dev/null 2>&1 9>&- &
    PID=$!
    START=$(process_start "$PID")
    sleep 0.5
    alive || exit 2
    if ! printf '%s\t%s\t%s\t%s\n' "$(date +%s)" "$FILE" "$PID" "$START" >"$STATE"; then
      alive && kill -INT "$PID"
      exit 2
    fi
    echo "$FILE" ;;
  stop)
    alive || { rm -f "$STATE"; exit 1; }
    kill -INT "$PID" || exit 4
    for _ in {1..50}; do alive || break; sleep 0.1; done
    alive && exit 4
    rm -f "$STATE"
    [[ -s $FILE ]] || exit 2
    echo "$FILE" ;;
  *) echo "usage: record.sh start [screen|region] [--no-sound] [--mic] [--no-cursor] [--fps N] | stop | status" >&2; exit 2 ;;
esac
