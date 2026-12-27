#!/usr/bin/env bash
# Chameleon · tools/ink-ground.sh <monitor> <scale> — a small picture of one screen for the ink of the Inkform launcher, on
# stdout as base64 (PPM). It is never written to disk.
set -euo pipefail
[[ -n "${1:-}" && "${2:-}" =~ ^0?\.[0-9]+$|^1$ ]] || { echo "usage: ink-ground.sh <monitor> <scale 0-1>" >&2; exit 64; }
grim -t ppm -s "$2" -o "$1" - | base64 -w0
