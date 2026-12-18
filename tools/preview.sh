#!/usr/bin/env bash
# Chameleon · tools/preview.sh — run the shell from this working tree inside a headless sway and screenshot it, for
# sessions with no screen (cloud, CI). Needs sway, grim and qs on PATH (tools/preview-setup.sh installs them).
#
#   tools/preview.sh start                    copy the working tree, start sway (1920x1080) and the shell
#   tools/preview.sh shot <file.png> [geom]   screenshot; geom is grim's "x,y wxh" (e.g. "0,0 1920x44" for the top bar)
#   tools/preview.sh ipc <target> <fn> [args] qs ipc call against the preview shell (cfg open look, chameleon set …)
#   tools/preview.sh restart                  re-copy the working tree and restart only the shell
#   tools/preview.sh stop                     stop the shell and sway
#
# The shell runs from a copy, so the state/*.json it writes never lands in the repo. Qt's software renderer is used
# (no GPU here): layout, type and colour are real; ShaderEffect surfaces (glass, prism) do not draw.
set -uo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
umask 077
dir="${XDG_RUNTIME_DIR:-/tmp}/chameleon-preview-$UID"
private_dir() {
    mkdir -m 700 -- "$1" 2>/dev/null || true
    if [[ ! -d "$1" || -L "$1" || ! -O "$1" || $(stat -c %a -- "$1") != 700 ]]; then
        echo "unsafe preview directory: $1" >&2
        exit 1
    fi
}
private_dir "$dir"
run="$dir/xdg"; copy="$dir/shell"

copy_tree() {
    rm -rf "$copy"; mkdir -p "$copy"
    # one tar reading a NUL list (xargs could split it into several archives, and tar -x stops at the first)
    ( cd "$repo" && git ls-files -co --exclude-standard -z | grep -zv '^state/' \
        | tar --null --ignore-failed-read -T - -cf - ) | tar -xf - -C "$copy"
    [[ -f "$copy/shell.qml" ]] || { echo "[!] copying the working tree failed" >&2; return 1; }
}
start_shell() {
    WAYLAND_DISPLAY=wayland-1 XDG_RUNTIME_DIR="$run" QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software \
        setsid qs -p "$copy" > "$dir/shell.log" 2>&1 < /dev/null &
    save_pid "$dir/shell.pid" "$!" || return 1
    for _ in $(seq 1 30); do grep -q "Configuration Loaded" "$dir/shell.log" 2>/dev/null && break; sleep 0.5; done
    sleep 2
    grep -q "Configuration Loaded" "$dir/shell.log" || { echo "[!] shell did not load; see $dir/shell.log" >&2; return 1; }
}
process_start() {
    local stat fields
    IFS= read -r stat 2>/dev/null <"/proc/$1/stat" || return 1
    read -ra fields <<< "${stat##*) }"
    printf '%s\n' "${fields[19]}"
}
save_pid() {
    local start
    start=$(process_start "$2") || return 1
    printf '%s %s\n' "$2" "$start" > "$1"
}
stop_pid() {
    local pid start
    [[ -f "$1" && ! -L "$1" && -O "$1" ]] || return 0
    if read -r pid start < "$1" && [[ $pid =~ ^[1-9][0-9]*$ && $start =~ ^[0-9]+$ ]] &&
        [[ $pid -gt 1 && -O "/proc/$pid" && $(process_start "$pid") == "$start" ]]; then
        kill -- "$pid" 2>/dev/null || true
    fi
    rm -f -- "$1"
}

case "${1:-}" in
    start)
        for b in sway grim qs; do command -v "$b" >/dev/null || { echo "[!] $b not on PATH (run tools/preview-setup.sh)" >&2; exit 1; }; done
        private_dir "$run"
        printf 'output HEADLESS-1 resolution 1920x1080 position 0 0\noutput * bg #3a4a5a solid_color\ndefault_border none\n' > "$dir/sway.conf"
        XDG_RUNTIME_DIR="$run" WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman \
            setsid sway -c "$dir/sway.conf" > "$dir/sway.log" 2>&1 < /dev/null &
        save_pid "$dir/sway.pid" "$!" || exit 1
        for _ in $(seq 1 20); do [[ -S "$run/wayland-1" ]] && break; sleep 0.25; done
        [[ -S "$run/wayland-1" ]] || { echo "[!] sway did not start; see $dir/sway.log" >&2; exit 1; }
        copy_tree && start_shell && echo "preview running (logs: $dir)" ;;
    shot)
        [[ $# -ge 2 ]] || { echo "usage: $0 shot <file.png> [geom]" >&2; exit 2; }
        if [[ -n "${3:-}" ]]; then XDG_RUNTIME_DIR="$run" WAYLAND_DISPLAY=wayland-1 grim -g "$3" "$2"
        else XDG_RUNTIME_DIR="$run" WAYLAND_DISPLAY=wayland-1 grim "$2"; fi ;;
    ipc)
        shift; [[ $# -ge 2 ]] || { echo "usage: $0 ipc <target> <fn> [args…]" >&2; exit 2; }
        XDG_RUNTIME_DIR="$run" WAYLAND_DISPLAY=wayland-1 qs ipc -p "$copy" call "$@" 2>/dev/null ;;
    restart)
        stop_pid "$dir/shell.pid"; sleep 1; copy_tree && start_shell && echo "shell restarted" ;;
    stop)
        stop_pid "$dir/shell.pid"; stop_pid "$dir/sway.pid"; echo "preview stopped" ;;
    *) sed -n '2,13p' "$0" >&2; exit 2 ;;
esac
