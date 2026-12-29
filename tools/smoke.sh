#!/usr/bin/env bash
# Chameleon · tools/smoke.sh — start the shell, open every surface over IPC, report QML warnings.
#   tools/smoke.sh            full run (main shell)
#   tools/smoke.sh --lock     also preview the lock screen for 6 s (never locks the session)
#   tools/smoke.sh --static   pure checks only (contract gate + node checks); never starts or stops the shell
# Never writes state: only toggles UI (open → close). Restores chameleon.service if it was running.
# Log: $XDG_RUNTIME_DIR/chameleon-smoke.log · exit 0 = clean, 1 = warnings / failed IPC / failed lock preview, 2 = shell failed to start.
set -u
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
RUN="${XDG_RUNTIME_DIR:-/tmp}"
LOG="$RUN/chameleon-smoke.log"
LOCK=0; [[ "${1:-}" == "--lock" ]] && LOCK=1

if [[ "${1:-}" == "--static" ]]; then
  bad=0
  run() { printf '%-30s' "$1"; if out="$("${@:2}" 2>&1)"; then echo ok; else echo FAIL; echo "$out" | tail -n 15; bad=$((bad + 1)); fi; }
  run "contract (changed files)"   node "$ROOT/tools/lint-contract.mjs"
  for t in state-check state-revert-check invariants-check layout-edits-check edit-journal-check geometry-check frames-check bar-module-contract-check bar-presets-check; do
    run "$t" node "$ROOT/tools/$t.mjs"
  done
  (( bad )) && { echo "$bad static check(s) failed"; exit 1; }
  echo "static checks clean"; exit 0
fi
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

fails=0
# qs ipc exits 0 on "Function not found." / "Target not found.", so the reply text is checked too
call() {
  local out rc
  out="$("$QS" ipc -p "$ROOT" call "$@" 2>&1)"; rc=$?
  [[ -n "$out" ]] && echo "$out" >>"$LOG"
  if (( rc != 0 )) || grep -Eq '^(Function not found|Target not found|No running instances|Could not|ERR:)' <<<"$out"; then
    echo "[ipc] FAILED: call $* (exit $rc)" >>"$LOG"; fails=$((fails + 1))
  fi
}
step() { printf '%-28s' "$1"; echo "=== STEP: $1" >>"$LOG"; }
toggle() { local name="$1"; shift; step "$name"; call "$@"; sleep 0.9; call "$@"; sleep 0.4; echo ok; }

toggle "launcher"            chameleon launcher
toggle "clipboard"           chameleon clipboard
toggle "notifications"       chameleon notifications
toggle "edit mode + dock"    chameleon edit
toggle "bento"               chameleon bento home
toggle "desk pet"            chameleon petPreview
toggle "connections → bento" chameleon connections
toggle "mixer → bento"       chameleon mixer
toggle "wallpaper switcher"  chameleon wallpaper
toggle "deck: keys"          chameleon keys
toggle "deck: tools"         chameleon deck TOOLS
toggle "deck: commands"      chameleon deck COMMANDS
toggle "privacy panel"       chameleon privacy
toggle "setups panel"        chameleon setups
toggle "skins"               skins toggle
toggle "power menu"          chameleon power
for tab in bar geometry theme hypr frames; do
  step "SYS.CFG $tab"; call cfg open "$tab"; sleep 0.8; echo ok
done
call cfg close; sleep 0.4

if (( LOCK )); then
  step "lock preview (6 s)"
  echo "=== STEP: lock preview" >>"$LOG"
  LOCK_PREVIEW=6 "$QS" -p "$ROOT/lock/shell.qml" >>"$LOG" 2>&1
  rc=$?
  echo "exit $rc"
  (( rc == 0 )) || { echo "[lock] FAILED: preview exited $rc" >>"$LOG"; fails=$((fails + 1)); }
fi

sleep 1
kill -0 "$pid" 2>/dev/null || { echo "[FAIL] shell crashed during the run — see $LOG"; tail -n 30 "$LOG"; exit 2; }

# Any runtime WARN / CRITICAL line fails the run, plus the JS and QML error families and our own FAILED markers.
PAT='WARN|CRITICAL|SyntaxError|Cannot open:|FAILED:|ReferenceError|TypeError|is not defined|is not a type|Cannot (read|assign|call)|Unable to assign|module failed|qrc:|file:.*: (Warning|Error)|failed to load|Type .* unavailable|Binding loop|Non-existent attached object|Invalid property|Expected token'
echo
if grep -Eq "$PAT" "$LOG" || (( fails > 0 )); then
  echo "[FAIL] $(grep -Ec "$PAT" "$LOG") problem line(s), $fails failed IPC/lock step(s). Grouped by step:"
  awk -v pat="$PAT" '/^=== STEP:/ {s=$0; next} $0 ~ pat { h = (s ? s : "=== STARTUP"); if (h != last) { print h; last = h }; if (!seen[h $0]++) print "  " $0 }' "$LOG" | head -n 80
  echo; echo "Full log: $LOG"
  exit 1
fi
echo "[OK] no warnings, no failed IPC calls$( (( LOCK )) && echo ", lock preview exited 0"). Full log: $LOG"
echo "Not reachable over IPC — check by hand: inspector (Super+E, click a module)."
exit 0
