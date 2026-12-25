#!/usr/bin/env bash
# Chameleon · tools/rescue.sh — first aid when the shell or the lock screen is stuck. Works from a terminal and from a
# text console: press Ctrl+Alt+F3, log in, run it, then go back with Ctrl+Alt+F1 (or F2).
#   rescue.sh status     what is running now
#   rescue.sh restart    restart the shell
#   rescue.sh safe       start the shell with its default look, your settings untouched (restart brings them back)
#   rescue.sh unlock     open a lock screen that no longer reacts (asks first), then restart the shell
#   rescue.sh install    add the short command "chameleon-rescue"
# It never changes settings or Hyprland's files.
set -uo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
UNIT=chameleon.service
UID_="$(id -u)"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$UID_}"
say() { printf '%s\n' "$*"; }
die() { printf '[!] %s\n' "$*" >&2; exit 1; }

# a text console knows nothing of the desktop: take the newest Hyprland whose process is alive
if [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" || ! -S "$XDG_RUNTIME_DIR/hypr/${HYPRLAND_INSTANCE_SIGNATURE:-}/.socket.sock" ]]; then
    unset HYPRLAND_INSTANCE_SIGNATURE
    while IFS= read -r dir; do
        read -r hpid 2>/dev/null <"$dir/hyprland.lock" || continue
        [[ $hpid =~ ^[1-9][0-9]*$ && -S "$dir/.socket.sock" ]] && kill -0 "$hpid" 2>/dev/null || continue
        export HYPRLAND_INSTANCE_SIGNATURE="${dir##*/}"; break
    done < <(ls -1dt "$XDG_RUNTIME_DIR"/hypr/*/ 2>/dev/null | sed 's|/$||')
fi
desktop() { [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; }

# our own processes whose command line has exactly this argument (never a match inside a longer one, such as an editor's)
with_arg() {
    local want="$1" p a
    for p in $(pgrep -u "$UID_" "${@:2}"); do
        while IFS= read -r -d '' a; do
            if [[ "$(readlink -f -- "$a" 2>/dev/null)" == "$want" ]]; then echo "$p"; break; fi
        done 2>/dev/null <"/proc/$p/cmdline"
    done
}
watchdogs() { with_arg "$ROOT/tools/lock.sh" -x "lock.sh|bash"; }
lockers() { with_arg "$ROOT/lock/shell.qml" -f quickshell; with_arg "$ROOT/lock/shell.qml" -x qs; pgrep -u "$UID_" -x hyprlock; }
gone() { local i; for i in {1..20}; do [[ -n "$("$1")" ]] || return 0; sleep 0.1; done; return 1; }
stop_all() {   # name of the lister: ask, wait two seconds, then insist
    local p; p="$("$1")"; [[ -z "$p" ]] && return 0
    # shellcheck disable=SC2086
    kill $p 2>/dev/null; gone "$1" && return 0
    p="$("$1")"; kill -KILL $p 2>/dev/null; gone "$1"
}

sc() { systemctl --user "$@"; }
has_unit() { sc cat "$UNIT" >/dev/null 2>&1; }
start_shell() {   # $1 = 1: safe mode
    has_unit || die "$UNIT is not set up. Start the shell by hand: qs -p $ROOT"
    sc reset-failed "$UNIT" 2>/dev/null
    if [[ "${1:-0}" == 1 ]]; then sc set-environment CHAMELEON_SAFE_MODE=1; else sc unset-environment CHAMELEON_SAFE_MODE; fi
    sc restart "$UNIT"; local rc=$? i
    sc unset-environment CHAMELEON_SAFE_MODE      # for this start only
    if (( rc == 0 )); then
        for i in 1 2 3 4 5 6; do sleep 0.5; [[ "$(sc is-active "$UNIT")" == active ]] || { rc=1; break; }; done
    fi
    (( rc == 0 )) && return 0
    say "[!] The shell did not stay up. Its last words:"
    journalctl --user -u "$UNIT" -n 12 --no-pager 2>/dev/null
    [[ "${1:-0}" == 1 ]] || say "Try: $0 safe"
    return 1
}

case "${1:-help}" in
    status)
        if has_unit; then say "Shell: $(sc is-active "$UNIT")"; else say "Shell: $UNIT is not set up"; fi
        if [[ -n "$(lockers)" ]]; then say "Lock screen: up"; else say "Lock screen: not running"; fi
        if desktop; then say "Hyprland: running"; else say "Hyprland: not running"; fi ;;
    restart) start_shell || exit 1; say "The shell is running." ;;
    safe) start_shell 1 || exit 1; say "The shell is running with its default look. Your settings are untouched: '$0 restart' brings them back." ;;
    unlock)
        desktop || die "Hyprland is not running, so nothing is locked."
        command -v hyprctl >/dev/null || die "hyprctl is missing."
        [[ -t 0 ]] || die "Run this yourself, in a terminal or a text console."
        read -r -p "This opens the desktop without its lock screen. Type yes to go on: " answer
        [[ "$answer" == yes ]] || die "Nothing changed."
        # the watchdog first: it answers a dead lock screen with hyprlock
        stop_all watchdogs && stop_all lockers || die "The lock screen could not be stopped."
        reply=""
        for _ in {1..10}; do      # Hyprland notices a moment later, and refuses while a lock screen is still there
            reply="$(hyprctl eval 'hl.clear_crashed_lockscreen()' 2>&1)"
            [[ "$reply" == ok* || "$reply" == *"not locked"* ]] && break
            sleep 0.3
        done
        if [[ "$reply" != ok* && "$reply" != *"not locked"* ]]; then
            say "[!] Hyprland did not open: $reply"
            die "Lock it again with '$ROOT/tools/lock.sh', or log out: hyprctl dispatch 'hl.dsp.exit()'"
        fi
        rm -f -- "$XDG_RUNTIME_DIR/chameleon-lock.locked"
        say "The desktop is open."
        start_shell || exit 1; say "The shell is running." ;;
    install)
        mkdir -p "$HOME/.local/bin" || exit 1
        link="$HOME/.local/bin/chameleon-rescue"
        [[ ! -e "$link" || -L "$link" ]] || die "$link exists and is not ours."
        ln -sfn "$ROOT/tools/rescue.sh" "$link" || exit 1
        say "Added: chameleon-rescue"
        case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) say "Your PATH does not include ~/.local/bin, so type ~/.local/bin/chameleon-rescue." ;; esac ;;
    help|-h|--help) sed -n '2,9s/^# \{0,1\}//p' "$0" ;;
    *) sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
