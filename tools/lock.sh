#!/usr/bin/env bash
# Chameleon · tools/lock.sh — lock the session with the Chameleon lock (lock/shell.qml).
# Same safety design as the old halo lock: a broken lock can never leave you stuck or unlocked:
#   - the lock must confirm the session is locked within 4 s ($XDG_RUNTIME_DIR/chameleon-lock.locked),
#     otherwise it is killed and hyprlock locks instead;
#   - if it ends any way other than an unlock (exit 0) — crash, kill — hyprlock takes over
#     (Hyprland keeps the session locked meanwhile: misc.allow_session_lock_restore).
# Engine: settings.json lock.engine = "hyprlock" → hyprlock only.
# Emergency from a TTY (Ctrl+Alt+F3): pkill -f "chameleon/lock/shell.qml" → hyprlock appears.
set -u
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"   # shell root, wherever it is installed
QML="$ROOT/lock/shell.qml"
S="$HOME/.config/hypr/scripts"
RUN="${XDG_RUNTIME_DIR:-/tmp}"
pidof hyprlock >/dev/null && exit 0
pgrep -f "^quickshell -n -p $QML" >/dev/null && exit 0
# --fx (Super+L): the short glitch Panic plays, running while the lock comes up
[[ "${1:-}" == --fx && -x "$S/screen-fx.sh" ]] && setsid -f "$S/screen-fx.sh" glitch 380 >/dev/null 2>&1

# hyprlock (the fallback) reads $wallpaper from here
mkdir -p "$HOME/.cache/hyprlock"
wall="$(cat "$HOME/.local/state/chameleon/wallpaper" 2>/dev/null || true)"
[[ -f "$wall" ]] || wall=screenshot
echo "\$wallpaper = $wall" > "$HOME/.cache/hyprlock/wallpaper.conf"

[[ -x "$S/sound.sh" ]] && "$S/sound.sh" lock 2>/dev/null
# Settings → Apps → Clipboard: wipe the history on lock
[[ "$(jq -r '.clipboard.clear_on_lock // false' "$HOME/.config/hypr/settings.json" 2>/dev/null)" == true ]] && { cliphist wipe; wl-copy --clear; }
# USB guard: while locked, new external USB devices get no driver
[[ -x "$S/usb-watch.py" ]] && "$S/usb-watch.py" locked 2>/dev/null

chameleon_lock() {
    local mark="$RUN/chameleon-lock.locked" snap="$RUN/chameleon-lock-snap-" pid rc o
    rm -f "$mark"
    trap 'rm -f "$snap"*.jpg' RETURN
    (   # the desktop as it is now, per output (dimmed behind the lock). tmpfs, 0600, removed after.
        umask 077
        for o in $(hyprctl monitors -j 2>/dev/null | jq -r '.[].name'); do grim -o "$o" -t jpeg -q 80 "$snap$o.jpg" 2>/dev/null & done
        wait
    )
    quickshell -n -p "$QML" &>/dev/null &
    pid=$!
    for _ in {1..40}; do
        [[ -e $mark ]] && break
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.1
    done
    if [[ ! -e $mark ]]; then          # never locked: don't leave the session open
        kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
        logger -t chameleon-lock "the Chameleon lock never confirmed: hyprlock instead"
        return 1
    fi
    wait "$pid"; rc=$?
    rm -f "$mark"
    (( rc == 0 )) && { unlock_sound=0; return 0; }   # the lock played it
    logger -t chameleon-lock "Chameleon lock exited with $rc while locked: hyprlock takes over"
    hyprlock
    return 0
}
unlock_sound=1
engine="$(jq -r '.lock.engine // "chameleon"' "$HOME/.config/hypr/settings.json" 2>/dev/null)"
if [[ $engine == hyprlock ]] || ! chameleon_lock; then
    hyprlock "$@"
fi
[[ -x "$S/usb-watch.py" ]] && setsid -f "$S/usb-watch.py" unlocked >/dev/null 2>&1
(( unlock_sound )) && [[ -x "$S/sound.sh" ]] && "$S/sound.sh" unlock 2>/dev/null
exit 0
