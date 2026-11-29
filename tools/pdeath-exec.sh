#!/usr/bin/env bash
# pdeath-exec.sh CMD [ARGS...] — run a long-lived helper (nmcli monitor, cava) so it gets SIGTERM when the shell
# that started it dies, even on SIGKILL (hard-killed QA copies used to leave orphans reparented to systemd --user).
# Exit 3 when CMD (or setpriv, util-linux) is missing; otherwise the helper's own exit code.
set -u
[ $# -ge 1 ] || { echo "[!] pdeath-exec: no command given" >&2; exit 2; }
command -v "$1" >/dev/null 2>&1 || { echo "[!] $1 not found — install the package that provides it" >&2; exit 3; }
command -v setpriv >/dev/null 2>&1 || { echo "[!] setpriv not found — install util-linux" >&2; exit 3; }
exec setpriv --pdeathsig TERM -- "$@"
