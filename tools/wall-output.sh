#!/usr/bin/env bash
# Chameleon · tools/wall-output.sh IMG OUTPUTS — paint the current wallpaper on newly plugged outputs (chameleon-kmv).
# OUTPUTS: comma-separated output names. Waits up to ~3 s for awww-daemon to list them, then draws without a transition.
# Called by services/WallpaperService.qml; no matugen run, no metadata rewrite (the picture did not change).
set -euo pipefail
IMG="${1:-}"
OUTS="${2:-}"
[[ -f "$IMG" ]] || { echo "[!] wall-output: not a file: $IMG" >&2; exit 2; }
[[ "$OUTS" =~ ^[A-Za-z0-9_.-]+(,[A-Za-z0-9_.-]+)*$ ]] || { echo "[!] wall-output: bad output list: $OUTS" >&2; exit 2; }
command -v awww >/dev/null 2>&1 || exit 0
IFS=, read -r -a want <<<"$OUTS"
for _ in $(seq 1 10); do
  listed=$(awww query 2>/dev/null || true)
  ready=1
  for o in "${want[@]}"; do grep -q -- ": $o:" <<<"$listed" || ready=0; done
  (( ready )) && break
  sleep 0.3
done
exec awww img -o "$OUTS" --transition-type none -- "$IMG"
