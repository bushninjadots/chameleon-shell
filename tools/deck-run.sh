#!/usr/bin/env bash
# Chameleon · tools/deck-run.sh MODE COMMAND [ARG…] — run a Command Deck row exactly as if typed in fish.
#   term  → kitty --hold (one-shot command, output stays until you close the window)
#   tui   → kitty (interactive program: btop, yazi, lazygit…)
#   quiet → detached, no window, no notification (shell IPC rows)
#   bg    → detached; a notification reports the exit code and the last output line when it finishes
set -uo pipefail
MODE="${1:-term}"; CMD="${2:-}"
[[ -z "$CMD" ]] && exit 2
shift 2
case "$MODE" in
  # terminals start in their own scope (app-run.sh), not inside chameleon.service (chameleon-e9o)
  term) exec setsid -f "$(dirname "$0")/app-run.sh" kitty --hold --title "Chameleon Command Deck" fish -c "$CMD" -- "$@" >/dev/null 2>&1 ;;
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
  *) echo "usage: deck-run.sh term|tui|quiet|bg COMMAND" >&2; exit 2 ;;
esac
