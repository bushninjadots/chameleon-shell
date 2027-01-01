#!/usr/bin/env bash
# subject-helper.sh — fetch the helper that finds the subject of a photo for the Ash figure (find-subject.py): the small U-2-Net model
# (4.5 MB, Apache-2.0) and, when Python has no onnxruntime yet, a private copy of it (about 140 MB). Nothing outside
# $XDG_DATA_HOME/chameleon/subject changes; "subject-helper.sh remove" takes it away again. Prints one line per step.
set -euo pipefail

DIR="${XDG_DATA_HOME:-$HOME/.local/share}/chameleon/subject"
URL="https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2netp.onnx"
SUM="309c8469258dda742793dce0ebea8e6dd393174f89934733ecc8b14c76f4ddd8"

if [[ "${1:-}" == remove ]]; then rm -rf -- "$DIR"; echo "Removed."; exit 0; fi
command -v curl >/dev/null || { echo "Needs curl." >&2; exit 1; }
mkdir -p -- "$DIR"
exec 9>"$DIR/.lock"; flock -n 9 || { echo "It is being fetched already." >&2; exit 1; }

if ! python3 -c 'import onnxruntime, numpy' 2>/dev/null && ! "$DIR/venv/bin/python" -c 'import onnxruntime, numpy' 2>/dev/null; then
  echo "Getting onnxruntime…"
  rm -rf -- "$DIR/venv"
  python3 -m venv "$DIR/venv" || { echo "Python could not make a private folder for it." >&2; exit 1; }
  "$DIR/venv/bin/python" -m pip install --quiet --disable-pip-version-check --only-binary :all: onnxruntime numpy >&2 \
    || { rm -rf -- "$DIR/venv"; echo "onnxruntime could not be installed. On Arch: pacman -S python-onnxruntime, then try again." >&2; exit 1; }
fi
# the model comes last: with it in place the helper counts as installed
if ! echo "$SUM  $DIR/u2netp.onnx" | sha256sum --check --status 2>/dev/null; then
  echo "Getting the model…"
  PART="$DIR/u2netp.part"; trap 'rm -f -- "$PART"' EXIT
  curl -fsSL --proto "=https" --max-filesize 50M --max-time 300 -o "$PART" "$URL" || { echo "The model could not be downloaded." >&2; exit 1; }
  echo "$SUM  $PART" | sha256sum --check --status || { echo "The download is damaged. Nothing was installed." >&2; exit 1; }
  mv -f -- "$PART" "$DIR/u2netp.onnx"
fi
echo "Ready."
