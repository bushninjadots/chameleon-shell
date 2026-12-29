#!/usr/bin/env bash
# Chameleon · tools/deck-run.sh [--log ID NAME] MODE COMMAND [ARG…] — run a Command Deck row exactly as if typed in fish.
#   term  → the dropdown terminal (Super+`), as a new tab held at a prompt; starts the dropdown if it is not running
#   split → the same, as a new split pane beside the dropdown's current one (Alt+Enter in the deck)
#   tui   → kitty (interactive program: btop, yazi, lazygit…)
#   quiet → detached, no window, no notification (shell IPC rows)
#   bg    → detached; a notification reports the exit code and the last output line when it finishes
#   watch → foreground, output on stdout: the deck streams it into its inspector (Shift+Enter) and reads the exit code
# --log: note it in the deck's History (deck-log.py), under the row's ID and NAME.
set -uo pipefail
LOG=(); if [[ "${1:-}" == --log ]]; then LOG=("$(dirname "$0")/deck-log.py" "${2:-}" "${3:-}"); shift 3; fi
MODE="${1:-term}"; CMD="${2:-}"
[[ -z "$CMD" ]] && exit 2
shift 2
if ! command -v fish >/dev/null; then
  SAY="fish is not installed, and the Command Deck runs its commands in it. Run ~/.config/quickshell/chameleon/install.sh to add it."
  if [[ $MODE == watch ]]; then echo "[!] $SAY"; else notify-send -a chameleon -u critical "[!] Command Deck" "$SAY"; fi
  exit 127
fi
# the deck-log wrapper is itself a fish command, so what starts it (the dropdown's launcher, kitty) sees what it always did
if (( ${#LOG[@]} )); then set -- "${LOG[@]}" "$MODE" "$CMD" "$@"; CMD='command $argv'; fi
case "$MODE" in
  # terminals start in their own scope (app-run.sh), not inside chameleon.service (chameleon-e9o)
  # the dropdown's own launcher places it under the bar strip; plain quick-access-terminal if it is missing
  term|split) DROP="$HOME/.config/hypr/backends/dropdown.sh"; SPLIT=(); [[ $MODE == split ]] && SPLIT=(--split)
        if [[ -x "$DROP" ]]; then exec setsid -f "$(dirname "$0")/app-run.sh" "$DROP" run "${SPLIT[@]}" fish -c "$CMD" -- "$@" >/dev/null 2>&1
        else exec setsid -f "$(dirname "$0")/app-run.sh" kitten quick-access-terminal --if-running=new-tab --hold fish -c "$CMD" -- "$@" >/dev/null 2>&1; fi ;;
  tui)  exec setsid -f "$(dirname "$0")/app-run.sh" kitty --title "Chameleon Command Deck" fish -c "$CMD" -- "$@" >/dev/null 2>&1 ;;
  quiet) setsid -f fish -c "$CMD" -- "$@" </dev/null >/dev/null 2>&1 ;;
  bg)
    (
      LOG="$(mktemp -t chameleon-deck.XXXXXX)"
      fish -c "$CMD" -- "$@" >"$LOG" 2>&1; RC=$?
      LAST="$(tail -n 1 "$LOG" | cut -c1-120)"
      if [[ $RC -eq 0 ]]; then notify-send -a chameleon "Command Deck finished" "${LAST:-exit 0}"
      else notify-send -a chameleon -u critical "[!] Command Deck failed ($RC)" "${LAST:-no output}"; fi
      rm -f "$LOG"
    ) </dev/null >/dev/null 2>&1 &
    disown ;;
  # not through a second fish, which would keep the stop signal to itself
  watch) if (( ${#LOG[@]} )); then exec "$@" </dev/null 2>&1; fi
         exec fish -c "$CMD" -- "$@" </dev/null 2>&1 ;;
  *) echo "usage: deck-run.sh term|split|tui|quiet|bg|watch COMMAND" >&2; exit 2 ;;
esac
