#!/usr/bin/env bash
# Chameleon · tools/check-wallpapers.sh [DIR] [OPTIONS]
# Validates wallpapers against monitor resolution & orientation; passing files move to DIR/passed/.
# Usage:
#   check-wallpapers.sh [DIR] [--min WxH] [--copy] [--dry-run] [--upscale] [--portrait-ok] [--model NAME]
set -uo pipefail

DIR="."
POS_DIR_SET=0
MIN_W="${MIN_W:-0}"
MIN_H="${MIN_H:-0}"
MODE="move"
OUTPUT=""
UPSCALE=0
PORTRAIT_OK=0
MODEL="${MODEL:-realesrgan-x4plus}"

usage() {
  cat << 'EOF'
Usage: check-wallpapers.sh [DIR] [options]
  DIR              Folder to scan (default: current directory; skips passed/ and failed/)
  --min WxH        Minimum resolution (default: auto from hyprctl monitors, fallback 1920x1080)
  --output DIR     Save passing and upscaled images to DIR (default: input/passed/)
  --copy           Copy passing images instead of moving them
  --dry-run        Report without moving, copying, or upscaling files
  --upscale        4x AI-upscale landscape images below --min that reach >= --min at 4x (needs realesrgan-ncnn-vulkan)
  --model NAME     Real-ESRGAN model for --upscale (default: realesrgan-x4plus)
  --portrait-ok    Accept portrait images (h > w) if pixel dimensions meet --min
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --min)
      shift
      [[ "${1:-}" =~ ^([0-9]+)x([0-9]+)$ ]] || { echo "invalid --min WxH: ${1:-}" >&2; exit 2; }
      MIN_W="${BASH_REMATCH[1]}"; MIN_H="${BASH_REMATCH[2]}" ;;
    --copy) MODE="copy" ;;
    --output) shift; [[ -n "${1:-}" ]] || { echo "missing --output directory" >&2; exit 2; }; OUTPUT="$1" ;;
    --move) MODE="move" ;;
    --dry-run|-n) MODE="dry" ;;
    --upscale) UPSCALE=1 ;;
    --portrait-ok) PORTRAIT_OK=1 ;;
    --model) shift; MODEL="${1:-$MODEL}" ;;
    -*) echo "unknown option: $1" >&2; usage >&2; exit 2 ;;
    *)
      if [[ $POS_DIR_SET -eq 0 ]]; then DIR="$1"; POS_DIR_SET=1
      else echo "unexpected argument: $1" >&2; exit 2; fi ;;
  esac
  shift
done

[[ -d "$DIR" ]] || { echo "not a directory: $DIR" >&2; exit 1; }
DIR="$(realpath -- "$DIR")" || exit 1

if [[ "$MIN_W" -le 0 || "$MIN_H" -le 0 ]]; then
  if command -v hyprctl >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1; then
    read -r MIN_W MIN_H < <(hyprctl monitors -j 2>/dev/null | python3 -c '
import json, sys
try:
    ms = [m for m in json.load(sys.stdin) if not m.get("disabled")]
    m = next((x for x in ms if x.get("focused")), ms[0] if ms else {})
    print(int(m.get("width", 1920)), int(m.get("height", 1080)))
except Exception:
    print("1920 1080")' 2>/dev/null) || { MIN_W=1920; MIN_H=1080; }
  else
    MIN_W=1920; MIN_H=1080
  fi
fi

HAVE_VIPS=0; command -v vipsheader >/dev/null 2>&1 && HAVE_VIPS=1
HAVE_MAGICK=0; command -v magick >/dev/null 2>&1 && HAVE_MAGICK=1
HAVE_ESRGAN=0; command -v realesrgan-ncnn-vulkan >/dev/null 2>&1 && HAVE_ESRGAN=1

image_dims() {
  local f="$1" out="" turned=""
  if [[ $HAVE_VIPS -eq 1 ]]; then
    out="$(vipsheader "$f" 2>/dev/null)" || out=""
    if [[ "$out" =~ ([0-9]+)x([0-9]+)[[:space:]] ]]; then
      local w="${BASH_REMATCH[1]}" h="${BASH_REMATCH[2]}"
      # a photo stored on its side (EXIF orientation 5 to 8) counts as it is shown
      [[ "${f,,}" =~ \.jpe?g$ ]] && turned="$(vipsheader -f orientation "$f" 2>/dev/null)"
      if [[ "$turned" =~ ^[5-8]$ ]]; then echo "$h $w"; else echo "$w $h"; fi
      return 0
    fi
  fi
  if [[ $HAVE_MAGICK -eq 1 ]]; then
    out="$(magick identify -ping -format '%w %h %[orientation]' -- "$f[0]" 2>/dev/null)" || out=""
    if [[ "$out" =~ ^([0-9]+)\ ([0-9]+)\ ?(.*)$ ]]; then
      if [[ "${BASH_REMATCH[3]}" =~ ^(Left|Right) ]]; then echo "${BASH_REMATCH[2]} ${BASH_REMATCH[1]}"
      else echo "${BASH_REMATCH[1]} ${BASH_REMATCH[2]}"; fi
      return 0
    fi
  fi
  return 1
}

unique_dest() {
  local dir="$1" base="$2"
  local stem="${base%.*}" ext="${base##*.}" dst="$dir/$base" n=2
  while [[ -e "$dst" ]]; do
    dst="$dir/${stem}-${n}.${ext}"
    n=$((n + 1))
  done
  printf '%s' "$dst"
}

PASSED_DIR="${OUTPUT:-$DIR/passed}"
if [[ "$MODE" != "dry" ]]; then
  mkdir -p -- "$PASSED_DIR" || exit 1
  PASSED_DIR="$(realpath -- "$PASSED_DIR")" || exit 1
fi

pass_n=0; up_n=0; small_n=0; port_n=0; bad_n=0; total=0; errors=0

printf "Checking %s (min %dx%d, mode=%s%s)\n" "$DIR" "$MIN_W" "$MIN_H" "$MODE" "$([[ $UPSCALE -eq 1 ]] && echo ', +upscale')"
while IFS= read -r -d '' f; do
  total=$((total + 1))
  name="$(basename "$f")"
  if ! dims="$(image_dims "$f")" || [[ -z "$dims" ]]; then
    bad_n=$((bad_n + 1))
    printf "  FAIL %-42s invalid/corrupt image\n" "$name"
    continue
  fi
  read -r w h <<< "$dims"
  if [[ "$w" -le 0 || "$h" -le 0 ]]; then
    bad_n=$((bad_n + 1))
    printf "  FAIL %-42s zero dimensions\n" "$name"
    continue
  fi
  if [[ $PORTRAIT_OK -eq 0 && $h -gt $w ]]; then
    port_n=$((port_n + 1))
    printf "  PORT %-42s %dx%d (portrait)\n" "$name" "$w" "$h"
    continue
  fi
  if [[ $w -ge $MIN_W && $h -ge $MIN_H ]]; then
    pass_n=$((pass_n + 1))
    note=""
    (( w * h * 4 > 256 * 1024 * 1024 )) && note=" [>256MB decoded]"
    if [[ "$MODE" == "dry" ]]; then
      printf "  PASS %-42s %dx%d%s\n" "$name" "$w" "$h" "$note"
    elif [[ "$PASSED_DIR" == "$DIR" ]] || { [[ -n "$OUTPUT" && "$MODE" == "copy" ]] && cmp -s -- "$f" "$PASSED_DIR/$name"; }; then
      printf "  PASS %-42s already in output\n" "$name"
    elif [[ "$MODE" == "copy" ]]; then
      dst="$(unique_dest "$PASSED_DIR" "$name")"
      if cp -p -- "$f" "$dst"; then
        printf "  PASS %-42s %dx%d -> %s%s\n" "$name" "$w" "$h" "$dst" "$note"
      else
        errors=$((errors + 1))
      fi
    else
      dst="$(unique_dest "$PASSED_DIR" "$name")"
      if mv -- "$f" "$dst"; then
        printf "  PASS %-42s %dx%d -> %s%s\n" "$name" "$w" "$h" "$dst" "$note"
      else
        errors=$((errors + 1))
      fi
    fi
    continue
  fi

  can_4x=0
  (( w * 4 >= MIN_W && h * 4 >= MIN_H )) && can_4x=1
  if [[ $UPSCALE -eq 1 && $can_4x -eq 1 && "$MODE" != "dry" ]]; then
    if [[ $HAVE_ESRGAN -eq 0 ]]; then
      echo "realesrgan-ncnn-vulkan not found; cannot upscale $name" >&2
      errors=$((errors + 1))
      small_n=$((small_n + 1))
      continue
    fi
    stem="${name%.*}"
    out_png="$(unique_dest "$PASSED_DIR" "${stem}-4x.png")"
    if realesrgan-ncnn-vulkan -i "$f" -o "$out_png" -n "$MODEL" >/dev/null 2>&1; then
      up_n=$((up_n + 1))
      printf "  UP4X %-42s %dx%d -> %s\n" "$name" "$w" "$h" "$out_png"
    else
      errors=$((errors + 1))
      bad_n=$((bad_n + 1))
      printf "  FAIL %-42s %dx%d (upscale failed)\n" "$name" "$w" "$h"
    fi
  else
    small_n=$((small_n + 1))
    hint=""
    [[ $can_4x -eq 1 ]] && hint=" (4x -> $((w*4))x$((h*4)))"
    printf "  SMAL %-42s %dx%d%s\n" "$name" "$w" "$h" "$hint"
  fi
done < <(find -L "$DIR" -maxdepth 1 -type f \( \
  -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.gif' -o -iname '*.avif' -o -iname '*.bmp' -o \
  -iname '*.tif' -o -iname '*.tiff' -o -iname '*.svg' -o -iname '*.svgz' -o -iname '*.ico' -o -iname '*.heic' -o -iname '*.heif' -o -iname '*.jxl' \
\) -print0 | sort -z)

printf "Done: %d scanned | %d passed | %d upscaled | %d small | %d portrait | %d invalid\n" \
  "$total" "$pass_n" "$up_n" "$small_n" "$port_n" "$bad_n"
if (( errors > 0 )); then
  printf "Export finished with %d error(s). Check the output folder.\n" "$errors"
  exit 1
fi
