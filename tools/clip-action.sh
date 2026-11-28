#!/usr/bin/env bash
set -euo pipefail
case "${1:-}" in
  copy)
    cliphist decode "$2" | wl-copy
    ;;
  delete)
    printf '%s\n' "$2" | cliphist delete
    ;;
  *)
    exit 2
    ;;
esac
