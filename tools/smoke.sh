#!/usr/bin/env bash
# Chameleon · tools/smoke.sh — start the shell, open every surface over IPC, report QML warnings.
#   tools/smoke.sh            full run (main shell)
#   tools/smoke.sh --lock     also preview the lock screen for 6 s (never locks the session)
# Never writes state: only toggles UI (open → close). Restores chameleon.service if it was running.
# Log: $XDG_RUNTIME_DIR/chameleon-smoke.log · exit 0 = clean, 1 = warnings found, 2 = shell failed to start.
set -u
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
RUN="${XDG_RUNTIME_DIR:-/tmp}"
LOG="$RUN/chameleon-smoke.log"
LOCK=0; [[ "${1:-}" == "--lock" ]] && LOCK=1
QS="$(command -v qs || command -v quickshell)" || { echo "quickshell not found"; exit 2; }

svc_was_active=0
if systemctl --user is-active --quiet chameleon.service 2>/dev/null; then
  svc_was_active=1; systemctl --user stop chameleon.service
fi
pkill -f "quickshell.*-p $ROOT\$" 2>/dev/null; sleep 0.5

cleanup() {
  [[ -n "${pid:-}" ]] && kill "$pid" 2>/dev/null && wait "$pid" 2>/dev/null
  (( svc_was_active )) && systemctl --user start chameleon.service
}
trap cleanup EXIT

: > "$LOG"
"$QS" -p "$ROOT" >>"$LOG" 2>&1 &
pid=$!
for _ in {1..40}; do "$QS" ipc -p "$ROOT" show >/dev/null 2>&1 && break; sleep 0.25; done
kill -0 "$pid" 2>/dev/null || { echo "[FAIL] shell exited during startup — see $LOG"; tail -n 30 "$LOG"; exit 2; }
sleep 2   # let services settle (nmcli, hyprctl, pipewire)

call() { "$QS" ipc -p "$ROOT" call "$@" >>"$LOG" 2>&1 || echo "[ipc] call $* failed" >>"$LOG"; }
step() { printf '%-28s' "$1"; echo "=== STEP: $1" >>"$LOG"; }
toggle() { local name="$1"; shift; step "$name"; call "$@"; sleep 0.9; call "$@"; sleep 0.4; echo ok; }

toggle "launcher"            chameleon launcher
toggle "clipboard"           chameleon clipboard
toggle "notifications"       chameleon notifications
toggle "edit mode + dock"    chameleon edit
toggle "tactical island"     chameleon drawer
toggle "radial hub"          chameleon radial
toggle "wallpaper switcher"  chameleon wallpaper
toggle "keys panel"          chameleon keys
toggle "privacy panel"       chameleon privacy
toggle "setups panel"        chameleon setups
toggle "power menu"          chameleon power
for tab in bar geometry theme hypr frames radial; do
  step "SYS.CFG $tab"; call cfg open "$tab"; sleep 0.8; echo ok
done
call cfg close; sleep 0.4

if (( LOCK )); then
  step "lock preview (6 s)"
  echo "=== STEP: lock preview" >>"$LOG"
  LOCK_PREVIEW=6 "$QS" -p "$ROOT/lock/shell.qml" >>"$LOG" 2>&1
  echo "exit $?"
fi

sleep 1
kill -0 "$pid" 2>/dev/null || { echo "[FAIL] shell crashed during the run — see $LOG"; tail -n 30 "$LOG"; exit 2; }

PAT='ReferenceError|TypeError|is not defined|is not a type|Cannot (read|assign|call)|Unable to assign|module failed|qrc:|file:.*: (Warning|Error)|failed to load|Type .* unavailable|Binding loop|Non-existent attached object|Invalid property|Expected token'
echo
if grep -Eq "$PAT" "$LOG"; then
  echo "[WARN] QML problems found ($(grep -Ec "$PAT" "$LOG") lines). Grouped by step:"
  awk -v pat="$PAT" '/^=== STEP:/ {s=$0; next} $0 ~ pat { h = (s ? s : "=== STARTUP"); if (h != last) { print h; last = h }; if (!seen[h $0]++) print "  " $0 }' "$LOG" | head -n 80
  echo; echo "Full log: $LOG"
  exit 1
fi
echo "[OK] no QML warnings. Full log: $LOG"
echo "Not reachable over IPC — check by hand: NET drawer (click NET), mixer (click VOL), inspector (Super+E, click a module)."
exit 0
