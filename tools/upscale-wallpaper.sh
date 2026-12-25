#!/usr/bin/env bash
# Chameleon · tools/upscale-wallpaper.sh <input> [output] [model] [scale] [--clean]
# AI-upscales an image via realesrgan-ncnn-vulkan (defaults: suffix -4x.png, model realesrgan-x4plus).
set -uo pipefail

usage() {
  cat << 'EOF'
Usage: upscale-wallpaper.sh <input> [output] [model] [scale] [--clean]
  input   Source image (jpg/png/webp)
  output  Destination path (default: <input_stem>-<scale>x.png next to input)
  model   realesrgan-x4plus | 4xNomos8kSC | realesrgan-x4plus-anime | 4xHFA2k | realesr-animevideov3 (default: realesrgan-x4plus)
  scale   2 | 3 | 4 | WxH (default: 4; 4x models upscale at 4x then Lanczos-resize to 2x/3x or fit WxH via magick)
  --clean Apply a light edge-preserving denoise (magick) before upscaling
EOF
}

CLEAN=0
ARGS=()
for arg in "$@"; do
  case "$arg" in
    --clean) CLEAN=1 ;;
    -h|--help) usage; exit 0 ;;
    *) ARGS+=("$arg") ;;
  esac
done
set -- "${ARGS[@]}"

[[ $# -ge 1 ]] || { usage >&2; exit 2; }
command -v realesrgan-ncnn-vulkan >/dev/null 2>&1 || { echo "realesrgan-ncnn-vulkan not found on PATH" >&2; exit 1; }

IN="$1"
[[ -f "$IN" ]] || { echo "input not found: $IN" >&2; exit 1; }
MODEL="${3:-realesrgan-x4plus}"
REQ_SCALE="${4:-4}"
IS_SIZE=0
if [[ "$REQ_SCALE" =~ ^[0-9]+x[0-9]+$ ]]; then
  IS_SIZE=1
elif [[ ! "$REQ_SCALE" =~ ^[234]$ ]]; then
  echo "invalid scale: $REQ_SCALE (expected 2, 3, 4 or WxH)" >&2; exit 2
fi
# only the animevideov3 model exists in 2x and 3x; asked for those or WxH, the 4x models run at 4x
if [[ "$MODEL" == realesr-animevideov3 && $IS_SIZE -eq 0 ]]; then
  SCALE="$REQ_SCALE"
else
  SCALE=4
fi
if [[ -n "${2:-}" ]]; then
  OUT="$2"
else
  STEM="${IN%.*}"
  if (( IS_SIZE )); then
    OUT="${STEM}-${REQ_SCALE}.png"
  else
    OUT="${STEM}-${REQ_SCALE}x.png"
  fi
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
# optional --clean runs a light edge-preserving blur to reduce JPEG blocking before upscaling
if command -v magick >/dev/null 2>&1; then
  TURN="$(magick identify -ping -format '%[orientation]' "${IN}[0]" 2>/dev/null)" || TURN=""
  if (( CLEAN )) || [[ ! "${IN,,}" =~ \.(jpe?g|png|webp)$ ]] || [[ -n "$TURN" && "$TURN" != Undefined && "$TURN" != TopLeft ]]; then
    TMP="$(mktemp -d)"
    MAGICK_ARGS=("${IN}[0]" -auto-orient)
    (( CLEAN )) && MAGICK_ARGS+=(-selective-blur 0x0.8+5%)
    magick "${MAGICK_ARGS[@]}" "$TMP/in.png" 2>/dev/null && IN="$TMP/in.png"
  fi
fi
realesrgan-ncnn-vulkan -i "$IN" -o "$OUT" -n "$MODEL" -s "$SCALE" &
JOB=$!
wait "$JOB" || { drop_out; exit 1; }
# when a 4x model is asked for 2x, 3x or an exact WxH fit, resample the 4x output down with Lanczos
if (( IS_SIZE )) || [[ "$REQ_SCALE" -ne "$SCALE" ]]; then
  if command -v magick >/dev/null 2>&1 && magick identify -ping "$OUT" >/dev/null 2>&1; then
    if (( IS_SIZE )); then
      GEOM="${REQ_SCALE}>"
    else
      case "$REQ_SCALE" in
        2) GEOM="50%" ;;
        3) GEOM="75%" ;;
      esac
    fi
    [[ -n "$TMP" ]] || TMP="$(mktemp -d)"
    RESIZED="$TMP/resized.${OUT##*.}"
    if magick "$OUT" -filter Lanczos -resize "$GEOM" "$RESIZED" 2>/dev/null; then
      mv -f -- "$RESIZED" "$OUT"
    else
      drop_out
      exit 1
    fi
  fi
fi
if (( IS_SIZE )); then
  echo "Done: fitted to ${REQ_SCALE}, ${OUT##*/}"
else
  echo "Done: a ${REQ_SCALE}× larger copy, ${OUT##*/}"
fi
