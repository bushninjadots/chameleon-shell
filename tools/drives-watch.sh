#!/usr/bin/env bash
# drives-watch — keeps udevadm tied to parent Quickshell lifetime via PR_SET_PDEATHSIG.
set -euo pipefail
exec python3 -c '
import ctypes, os, signal
libc = ctypes.CDLL("libc.so.6")
libc.prctl(1, signal.SIGTERM)
os.execvp("udevadm", ["udevadm", "monitor", "--udev", "--subsystem-match=block"])
'
