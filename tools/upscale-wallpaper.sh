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
  scale   2 | 3 | 4 (default: 4; realesrgan-x4plus uses 4)
EOF
}

[[ $# -ge 1 ]] || { usage >&2; exit 2; }
[[ "$1" == "-h" || "$1" == "--help" ]] && { usage; exit 0; }
command -v realesrgan-ncnn-vulkan >/dev/null 2>&1 || { echo "realesrgan-ncnn-vulkan not found on PATH" >&2; exit 1; }

IN="$1"
[[ -f "$IN" ]] || { echo "input not found: $IN" >&2; exit 1; }
MODEL="${3:-realesrgan-x4plus}"
SCALE="${4:-4}"
if [[ -n "${2:-}" ]]; then
  OUT="$2"
else
  STEM="${IN%.*}"
  OUT="${STEM}-${SCALE}x.png"
fi

mkdir -p "$(dirname "$OUT")" || exit 1
realesrgan-ncnn-vulkan -i "$IN" -o "$OUT" -n "$MODEL" -s "$SCALE" || exit 1
echo "Upscaled ($MODEL ${SCALE}x) -> $OUT"
