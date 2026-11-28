#!/usr/bin/env bash
set -euo pipefail
SRC="$1"
DST="$2"
if command -v satty >/dev/null 2>&1; then
  exec satty --filename "$SRC" --output-filename "$DST" --early-exit --copy-command "wl-copy --type image/png"
fi
