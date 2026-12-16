#!/usr/bin/env bash
set -uo pipefail
STATE_DIR="$HOME/.local/state/chameleon"
case "${1:-}" in
  scan)
    DIR="${2:-$HOME/Pictures/Wallpapers}"
    SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
    "$SCRIPT_DIR/wall-image-list.sh" "$DIR" | while IFS= read -r -d '' path; do
      # The consumer reads newline-delimited records; never split a filename into false entries.
      [[ "$path" != *
      printf '%s\t%s\n' "$modified" "$path"
    done
    ;;
  init)
    command -v matugen >/dev/null 2>&1 && echo yes || echo no
    tr -d '\r\n' < "$STATE_DIR/wallpaper" 2>/dev/null || true
    echo
    tr -d '\r\n' < "$STATE_DIR/wallpaper-sort" 2>/dev/null || true
    echo
    ;;
  sort)
    mkdir -p "$STATE_DIR"
    printf '%s' "${2:-name}" > "$STATE_DIR/wallpaper-sort"
    ;;
  *)
    exit 2
    ;;
esac
\n'* && "$path" != *
      printf '%s\t%s\n' "$modified" "$path"
    done
    ;;
  init)
    command -v matugen >/dev/null 2>&1 && echo yes || echo no
    tr -d '\r\n' < "$STATE_DIR/wallpaper" 2>/dev/null || true
    echo
    tr -d '\r\n' < "$STATE_DIR/wallpaper-sort" 2>/dev/null || true
    echo
    ;;
  sort)
    mkdir -p "$STATE_DIR"
    printf '%s' "${2:-name}" > "$STATE_DIR/wallpaper-sort"
    ;;
  *)
    exit 2
    ;;
esac
\r'* ]] || continue
      modified=$(stat -c '%Y' -- "$path" 2>/dev/null) || continue
      printf '%s\t%s\n' "$modified" "$path"
    done
    ;;
  init)
    command -v matugen >/dev/null 2>&1 && echo yes || echo no
    tr -d '\r\n' < "$STATE_DIR/wallpaper" 2>/dev/null || true
    echo
    tr -d '\r\n' < "$STATE_DIR/wallpaper-sort" 2>/dev/null || true
    echo
    ;;
  sort)
    mkdir -p "$STATE_DIR"
    printf '%s' "${2:-name}" > "$STATE_DIR/wallpaper-sort"
    ;;
  *)
    exit 2
    ;;
esac
