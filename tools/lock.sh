#!/usr/bin/env bash
# Standalone lock watchdog. Never treat a failed locker as a successful unlock.
set -u
umask 077
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
QML="$ROOT/lock/shell.qml"
S="$HOME/.config/hypr/scripts"
RUN="${XDG_RUNTIME_DIR:-}"
settings="$HOME/.config/hypr/settings.json"
attempt=""
pid=""
confirmed=0
unlock_sound=1

log() { logger -t chameleon-lock -- "$*" 2>/dev/null || true; }
fail() { log "$*"; printf '%s\n' "$*" >&2; command -v notify-send >/dev/null && notify-send -u critical -a Chameleon "Lock failure" "$*" || true; }
cleanup() {
    [[ -z "$attempt" ]] || rm -rf -- "$attempt"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

private_run=0
if [[ -n "$RUN" && -d "$RUN" && ! -L "$RUN" ]] && [[ "$(stat -c '%u:%a' -- "$RUN" 2>/dev/null)" == "$(id -u):700" ]]; then
    private_run=1
    exec 9>"$RUN/chameleon-lock.guard" || exit 1
    if ! flock -n 9; then
        # Unlocked already, with its ink still leaving the screen: wait for that, so this request is not lost.
        compgen -G "$RUN/chameleon-lock.*/authenticated" >/dev/null && flock -w 5 9 || { log "Lock request already in progress"; exit 1; }
    fi
    attempt="$(mktemp -d "$RUN/chameleon-lock.XXXXXXXX")" || exit 1
fi
if pgrep -u "$(id -u)" -x hyprlock >/dev/null; then
    log "Fallback locker already running"; exit 1
fi

# The lock screen checks the password with one of the computer's own PAM services. Without one it would lock and then take
# no password at all, so that is settled before anything locks: hyprlock's, else the one for logging in.
PAM_DIR=/etc/pam.d
pam=""
for service in hyprlock login system-auth common-auth; do
    [[ -r "$PAM_DIR/$service" ]] && { pam="$service"; break; }
done
if [[ -z "$pam" ]] && ! command -v hyprlock >/dev/null; then
    fail "The screen was not locked: nothing here can check your password. Install hyprlock, then lock again."; exit 1
fi

# Never put desktop pixels or trusted markers in a shared /tmp directory.
# Optional background capture is bounded; default is an opaque lock surface.
if (( private_run )) && [[ "$(jq -r '.lock.capture_background // false' "$settings" 2>/dev/null)" == true ]]; then
    while IFS= read -r o; do
        [[ "$o" =~ ^[A-Za-z0-9._-]+$ ]] || continue
        timeout -k 0.1s 0.5s grim -o "$o" -t jpeg -q 80 "$attempt/snap-$o.jpg" 9>&- 2>/dev/null &
    done < <(timeout 0.5s hyprctl monitors -j 2>/dev/null | jq -r '.[].name')
    wait
fi
# --pour: ink runs over the desktop first (about half a second). Only for a lock someone asked for: sleep and idle lock at once.
pour=0; [[ "${1:-}" == --pour ]] && pour=1
if [[ "${1:-}" == --fx && -x "$S/screen-fx.sh" ]]; then
    setsid -f "$S/screen-fx.sh" glitch 380 9>&- >/dev/null 2>&1
fi
mkdir -p "$HOME/.cache/hyprlock"
wall="$(cat "$HOME/.local/state/chameleon/wallpaper" 2>/dev/null || true)"
# Do not request a screenshot for fallback: use the configured static wallpaper or an opaque background.
if [[ -f "$wall" && "$wall" != *$'\n'* && "$wall" != *$'\r'* ]]; then
    printf '$wallpaper = %s\n' "$wall" > "$HOME/.cache/hyprlock/wallpaper.conf"
else
    printf '$wallpaper = \n' > "$HOME/.cache/hyprlock/wallpaper.conf"
fi
# With the Sleeper (hud.sleeper.lock) such a lock closes at once instead, over a picture of the desktop that he draws in. It lies in
# the private attempt folder; the lock deletes it once the desktop is drawn in, and cleanup() does so in any case.
breath=0
figure="${XDG_DATA_HOME:-$HOME/.local/share}/chameleon/sleeper-figure.png.ok"
if (( pour && private_run )) && [[ -f "$figure" ]] && [[ "$(jq -r '.sleeper.lock != false' "$ROOT/state/hud.json" 2>/dev/null || echo true)" != false ]] \
    && [[ "$(jq -r '.reducedMotion // false' "$ROOT/state/theme.json" 2>/dev/null)" != true ]]; then
    while IFS= read -r o; do
        [[ "$o" =~ ^[A-Za-z0-9._-]+$ ]] || continue
        timeout -k 0.1s 0.6s grim -o "$o" -t ppm "$attempt/breath-$o.ppm" 9>&- 2>/dev/null &
    done < <(timeout 0.5s hyprctl monitors -j 2>/dev/null | jq -r '.[].name')
    wait
    if compgen -G "$attempt/breath-*.ppm" >/dev/null; then breath=1; pour=0; fi
fi
setsid -f "$ROOT/tools/sound.sh" lock 9>&- 2>/dev/null
if [[ "$(jq -r '.clipboard.clear_on_lock // false' "$settings" 2>/dev/null)" == true ]]; then
    timeout 1s cliphist wipe 2>/dev/null || true
    timeout 1s wl-copy --clear 2>/dev/null || true
fi
[[ -x "$S/usb-watch.py" ]] && timeout 1s "$S/usb-watch.py" locked 2>/dev/null

chameleon_lock() {
    local rc i
    CHAMELEON_LOCK_ATTEMPT="$attempt" LOCK_PAM="$pam" LOCK_PREVIEW=0 LOCK_POUR="$pour" LOCK_BREATH="$breath" quickshell -n -p "$QML" 9>&- >/dev/null 2>&1 &
    pid=$!
    for ((i=0;i<40;i++)); do
        [[ -f "$attempt/secure" ]] && break
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.1
    done
    if [[ ! -f "$attempt/secure" ]]; then
        kill "$pid" 2>/dev/null || true
        for ((i=0;i<10;i++)); do kill -0 "$pid" 2>/dev/null || break; sleep 0.1; done
        kill -KILL "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
        log "Primary lock did not confirm security; attempting fallback"
        return 1
    fi
    confirmed=1
    touch "$RUN/chameleon-lock.locked"
    wait "$pid"; rc=$?
    if (( rc == 0 )) && [[ -f "$attempt/authenticated" ]]; then
        unlock_sound=0
        return 0
    fi
    log "Primary locker ended without confirmed authentication (status $rc)"
    return 1
}

engine="$(jq -r '.lock.engine // "chameleon"' "$settings" 2>/dev/null)"
if (( private_run )) && [[ -n "$pam" && "$engine" != hyprlock ]] && chameleon_lock; then
    :
else
    # hyprlock owns its own authentication and compositor lock lifecycle.
    # No fabricated secure marker; its successful exit is its documented contract.
    if ! command -v hyprlock >/dev/null; then fail "No fallback locker available. Use the documented TTY recovery."; exit 1; fi
    hyprlock 9>&-; rc=$?
    if (( rc != 0 )); then fail "Fallback locker failed (status $rc). Session security is not confirmed."; exit "$rc"; fi
fi
if (( private_run )); then rm -f -- "$RUN/chameleon-lock.locked"; fi
[[ -x "$S/usb-watch.py" ]] && setsid -f "$S/usb-watch.py" unlocked 9>&- >/dev/null 2>&1
(( unlock_sound )) && "$ROOT/tools/sound.sh" unlock 2>/dev/null
exit 0
