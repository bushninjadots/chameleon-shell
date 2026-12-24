#!/usr/bin/env bash
# Chameleon · tools/upscale-wallpaper.sh <input> [output] [model] [scale]
# 4x AI-upscales an image via realesrgan-ncnn-vulkan (defaults: obok/suffix -4x.png, model realesrgan-x4plus).
set -uo pipefail

usage() {
  cat << 'EOF'
Usage: upscale-wallpaper.sh <input> [output] [model] [scale]
  input   Source image (jpg/png/webp)
  output  Destination path (default: <input_stem>-4x.png next to input, or ~/Pictures/Wallpapers/ if read-only)
  model   realesrgan-x4plus | realesrgan-x4plus-anime | realesr-animevideov3 (default: realesrgan-x4plus)
  scale   2 | 3 | 4 (default: 4; only realesr-animevideov3 does 2 and 3)
EOF
}

[[ $# -ge 1 ]] || { usage >&2; exit 2; }
[[ "$1" == "-h" || "$1" == "--help" ]] && { usage; exit 0; }
command -v realesrgan-ncnn-vulkan >/dev/null 2>&1 || { echo "realesrgan-ncnn-vulkan not found on PATH" >&2; exit 1; }

IN="$1"
[[ -f "$IN" ]] || { echo "input not found: $IN" >&2; exit 1; }
MODEL="${3:-realesrgan-x4plus}"
SCALE="${4:-4}"
# only the animevideov3 model exists in 2x and 3x; asked for those, the 4x models write a broken picture
[[ "$MODEL" == realesr-animevideov3 ]] || SCALE=4
if [[ -n "${2:-}" ]]; then
  OUT="$2"
else
  STEM="${IN%.*}"
  OUT="${STEM}-${SCALE}x.png"
fi

mkdir -p "$(dirname "$OUT")" || exit 1
TMP="" JOB="" KEEP=0
[[ ! -e "$OUT" ]] || KEEP=1    # a file that was there before is never removed
drop_out() { (( KEEP )) || rm -f -- "$OUT"; }
cleanup() { [[ -z "$TMP" ]] || rm -rf "$TMP"; }
trap cleanup EXIT
# stopped from the Studio: end the upscaler too, and leave no half-written picture behind
trap '[[ -z "$JOB" ]] || { kill "$JOB" 2>/dev/null; wait "$JOB" 2>/dev/null; }; drop_out; exit 143' TERM INT
# the upscaler reads jpg, png and webp and ignores a photo's rotation note: hand it an upright PNG otherwise
if command -v magick >/dev/null 2>&1; then
  TURN="$(magick identify -ping -format '%[orientation]' "${IN}[0]" 2>/dev/null)" || TURN=""
  if [[ ! "${IN,,}" =~ \.(jpe?g|png|webp)$ ]] || [[ -n "$TURN" && "$TURN" != Undefined && "$TURN" != TopLeft ]]; then
    TMP="$(mktemp -d)" && magick "${IN}[0]" -auto-orient "$TMP/in.png" 2>/dev/null && IN="$TMP/in.png"
  fi
fi
realesrgan-ncnn-vulkan -i "$IN" -o "$OUT" -n "$MODEL" -s "$SCALE" &
JOB=$!
wait "$JOB" || { drop_out; exit 1; }
echo "Done: a ${SCALE}× larger copy, ${OUT##*/}"
