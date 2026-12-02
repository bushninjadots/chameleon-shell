#!/usr/bin/env bash
# Chameleon · tools/app-run.sh [--dir DIR] CMD [ARGS…] — start a user app in its own transient scope under app.slice,
# so it is not part of chameleon.service: its memory and swap are not billed to the shell, and a shell restart never
# touches it (chameleon-e9o). Falls back to a plain exec only when the user systemd manager is not reachable, so a
# failing app is never started twice.
set -u
if [[ "${1:-}" == "--dir" ]]; then
    [[ $# -ge 3 ]] || { echo "usage: app-run.sh [--dir DIR] CMD [ARGS…]" >&2; exit 2; }
    dir=$2; shift 2
    [[ -d "$dir" ]] || { echo "[!] app-run: not a directory: $dir" >&2; exit 3; }
    cd -- "$dir" || exit 3
fi
[[ $# -gt 0 ]] || { echo "usage: app-run.sh [--dir DIR] CMD [ARGS…]" >&2; exit 2; }
name=$(basename -- "$1"); name=${name//[^A-Za-z0-9_.-]/_}; name=${name:0:40}
if command -v systemd-run >/dev/null 2>&1 && [[ -S "${XDG_RUNTIME_DIR:-/nonexistent}/systemd/private" ]]; then
    exec systemd-run --user --scope --quiet --collect --slice=app.slice \
        --unit="app-chameleon-${name}-$$-${RANDOM}" -- "$@"
fi
exec "$@"
