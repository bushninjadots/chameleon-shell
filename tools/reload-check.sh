#!/usr/bin/env bash
# reload-check.sh — did the live chameleon shell take the last edit? Run after editing QML (agents: every time).
#   1. the last hot reload in the chameleon.service journal: "Configuration Loaded" (exit 0) or the error chain (exit 4)
#   2. warns when an already-tracked QML file gained an inline `component X:`: Quickshell 0.3.2's hot reload rejects
#      that ("X is not a type", the whole config; reproduced 2026-12-20) though a fresh start loads it. Move such a
#      component into its own file.
# Usage: tools/reload-check.sh [seconds of journal to read, default 120]
# Exit: 0 loaded (or no reload in the window), 3 journalctl or git missing, 4 the last reload failed.
set -u
since="${1:-120}"
[[ "$since" =~ ^[0-9]+$ ]] || { echo "usage: reload-check.sh [seconds]" >&2; exit 2; }
command -v journalctl >/dev/null || { echo "[!] journalctl missing (systemd)" >&2; exit 3; }
command -v git >/dev/null || { echo "[!] git missing" >&2; exit 3; }
cd "$(dirname "$0")/.." || exit 2

warned=0
while IFS= read -r f; do
    [[ "$f" == *.qml ]] || continue
    before=$(git show "HEAD:$f" 2>/dev/null | grep -cE '^[[:space:]]*component [A-Z][A-Za-z0-9_]*[[:space:]]*:' || true)
    now=$(grep -cE '^[[:space:]]*component [A-Z][A-Za-z0-9_]*[[:space:]]*:' "$f" 2>/dev/null || true)
    if (( now > before )); then
        echo "[!] $f gained an inline component ($before → $now): the live hot reload rejects that; use its own file" >&2
        warned=1
    fi
done < <(git diff --name-only --diff-filter=M HEAD -- '*.qml')

log=$(journalctl --user -u chameleon.service --since "-${since}s" --no-pager -o cat 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g')
last=$(printf '%s\n' "$log" | grep -nE 'Configuration Loaded|Failed to load configuration' | tail -1)
if [[ -z "$last" ]]; then
    echo "no reload in the last ${since}s"
    exit 0
fi
if [[ "$last" == *"Configuration Loaded"* ]]; then
    echo "live shell: configuration loaded"
    exit 0
fi
line=${last%%:*}
echo "[!] live shell: the last reload FAILED (it keeps running the previous version):" >&2
printf '%s\n' "$log" | tail -n +"$line" | grep -E 'ERROR' | head -8 >&2
exit 4
