#!/usr/bin/env bash
# build-shaders.sh — compile components/shaders/*.frag|*.vert to .qsb with Qt's qsb (not on PATH on Arch).
#   tools/build-shaders.sh           rebuild every shader next to its source
#   tools/build-shaders.sh --check   rebuild into a temp dir and fail (exit 2) if a committed .qsb is stale
# Exit: 0 ok, 2 stale (--check), 3 qsb missing (package qt6-shadertools), other = compile failure.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dir="$here/components/shaders"
qsb="${QSB:-/usr/lib/qt6/bin/qsb}"
if [[ ! -x "$qsb" ]]; then
  qsb="$(command -v qsb || command -v qsb6 || true)"
fi
if [[ -z "$qsb" ]]; then
  echo "[!] qsb not found: install qt6-shadertools" >&2
  exit 3
fi
check=0
[[ "${1:-}" == "--check" ]] && check=1
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
stale=0
shopt -s nullglob
for src in "$dir"/*.frag "$dir"/*.vert; do
  name="$(basename "$src")"
  out="$tmp/$name.qsb"
  "$qsb" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$out" "$src"
  if (( check )); then
    if ! cmp -s "$out" "$src.qsb"; then
      echo "[!] stale: components/shaders/$name.qsb (run tools/build-shaders.sh)" >&2
      stale=1
    fi
  else
    cp "$out" "$src.qsb"
    echo "built components/shaders/$name.qsb"
  fi
done
exit $(( stale ? 2 : 0 ))
