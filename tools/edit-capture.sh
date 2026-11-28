#!/usr/bin/env bash
# Chameleon · tools/edit-capture.sh SRC DST — open a capture in satty; say so when satty is missing.
set -euo pipefail
SRC="$1"
DST="$2"
if command -v satty >/dev/null 2>&1; then
  exec satty --filename "$SRC" --output-filename "$DST" --early-exit --copy-command "wl-copy --type image/png"
fi
command -v notify-send >/dev/null 2>&1 \
  && notify-send -a chameleon "Capture editor missing" "Install satty to edit captures. Saved: $SRC"
exit 1
