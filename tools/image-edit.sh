#!/usr/bin/env bash
# image-edit.sh — save a turned, mirrored, cropped or converted copy of one image. The original is never touched.
# Usage: image-edit.sh <image> <output> [--turn 90|180|270] [--flip] [--crop X,Y,W,H]
# In that order, as the Studio's viewer shows it. --crop is in fractions of the turned picture (0 to 1).
set -euo pipefail

[[ $# -ge 2 ]] || { sed -n '3,4p' "$0" >&2; exit 2; }
SRC="$1"; OUT="$2"; shift 2
ops=(); crop=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --turn) [[ "${2:-}" =~ ^(90|180|270)$ ]] || { echo "Bad turn: ${2:-}" >&2; exit 2; }; ops+=(-rotate "$2"); shift ;;
    --flip) ops+=(-flop) ;;
    --crop) [[ "${2:-}" =~ ^[01](\.[0-9]+)?(,[01](\.[0-9]+)?){3}$ ]] || { echo "Bad crop: ${2:-}" >&2; exit 2; }; crop="$2"; shift ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done
[[ -f "$SRC" ]] || { echo "That file is not there any more." >&2; exit 2; }
[[ ! -e "$OUT" ]] || { echo "${OUT##*/} is there already." >&2; exit 1; }
command -v magick >/dev/null 2>&1 || { echo "Editing pictures needs ImageMagick (magick)." >&2; exit 1; }

mkdir -p -- "$(dirname -- "$OUT")"
if [[ -n "$crop" ]]; then
  read -r w h < <(magick "${SRC}[0]" -auto-orient ${ops[@]+"${ops[@]}"} -format '%w %h\n' info:) || { echo "Could not read ${SRC##*/}." >&2; exit 1; }
  geometry="$(LC_ALL=C awk -v w="$w" -v h="$h" -v c="$crop" 'BEGIN {
    split(c, f, ","); x = int(f[1] * w + 0.5); y = int(f[2] * h + 0.5); a = int(f[3] * w + 0.5); b = int(f[4] * h + 0.5)
    if (a > w - x) a = w - x; if (b > h - y) b = h - y
    if (a < 1 || b < 1) exit 1
    printf "%dx%d+%d+%d", a, b, x, y }')" || { echo "That crop is empty." >&2; exit 1; }
  ops+=(-crop "$geometry" +repage)
fi
PART="$(mktemp "$(dirname -- "$OUT")/.studio-edit.XXXXXX")"
trap 'rm -f -- "$PART"' EXIT
FORMAT="${OUT##*.}"; FORMAT="${FORMAT,,}"
magick "${SRC}[0]" -auto-orient ${ops[@]+"${ops[@]}"} -quality 95 "$FORMAT:$PART" || { echo "Could not save ${OUT##*/}." >&2; exit 1; }
chmod 644 -- "$PART"
mv -n -- "$PART" "$OUT"
echo "Saved ${OUT##*/}"
