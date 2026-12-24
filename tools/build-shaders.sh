#!/usr/bin/env bash
# build-shaders.sh — compile components/shaders/*.frag|*.vert to .qsb with Qt's qsb (not on PATH on Arch), and the ASCII
# wallpaper's modules/wallpaper/ascii/*.frag (GLSL 150+: their hash uses unsigned integers).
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
same() { node "$here/tools/qsb-same.mjs" "$1" "$2" 2>/dev/null; }   # not cmp: see qsb-same.mjs
compile_shader() {
  local src="$1" name="$2"
  shift 2
  out="$tmp/$name.qsb"
  "$qsb" --glsl "100 es,120,150" --hlsl 50 --msl 12 "$@" -o "$out" "$src"
  if (( check )); then
    if ! same "$out" "$dir/$name.qsb"; then
      echo "[!] stale: components/shaders/$name.qsb (run tools/build-shaders.sh)" >&2
      stale=1
    fi
  else
    cp "$out" "$dir/$name.qsb"
    echo "built components/shaders/$name.qsb"
  fi
}
for src in "$dir"/*.frag "$dir"/*.vert; do
  compile_shader "$src" "$(basename "$src")"
done
# The shared interactive rings add event uniforms. The standalone lock stays isolated.
compile_shader "$dir/inkform-ring.frag" arrival-core.frag -D ARRIVAL_CORE
ascii="$here/modules/wallpaper/ascii"
for src in "$ascii"/*.frag; do
  name="$(basename "$src")"
  out="$tmp/ascii-$name.qsb"
  "$qsb" --glsl "300 es,150,330" --hlsl 50 --msl 12 -o "$out" "$src"
  if (( check )); then
    if ! same "$out" "$ascii/$name.qsb"; then
      echo "[!] stale: modules/wallpaper/ascii/$name.qsb (run tools/build-shaders.sh)" >&2
      stale=1
    fi
  else
    cp "$out" "$ascii/$name.qsb"
    echo "built modules/wallpaper/ascii/$name.qsb"
  fi
done
# The standalone lock shares nothing with the shell at run time, so it has its own copies.
for name in inkseal-clock.vert inkseal-ring.vert inkseal-cover.frag inkwell-dot.frag sleeper-grains.vert sleeper-gaze.frag sleeper-breath.vert sleeper-cover.frag; do
  if (( check )); then
    if ! same "$tmp/$name.qsb" "$here/lock/$name.qsb"; then
      echo "[!] stale: lock/$name.qsb (run tools/build-shaders.sh)" >&2
      stale=1
    fi
  else
    cp "$tmp/$name.qsb" "$here/lock/$name.qsb"
  fi
done
exit $(( stale ? 2 : 0 ))
