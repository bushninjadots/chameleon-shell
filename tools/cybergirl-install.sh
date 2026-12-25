#!/usr/bin/env bash
# cybergirl-install.sh — keep a copy of the smoking girl (the places and colours of her grains, one PNG) in your own files, where
# the shell reads her. The shell runs this by itself at start (services/AshFigure.qml), so she stays when a later pull no
# longer has the picture: she is made from an illustration whose artist we do not know.
#   tools/cybergirl-install.sh [file.png]   default: the one in this repository, else the newest ~/Downloads/cybergirl-figure*.png
# Exit: 0 ok, 1 no usable file, 2 usage.
set -euo pipefail
dir="${XDG_DATA_HOME:-$HOME/.local/share}/chameleon"
dest="$dir/cybergirl-figure.png"
case "${1:-}" in
    -*) echo "usage: $0 [file.png]" >&2; exit 2 ;;
esac
src="${1:-}"
ours="$(cd "$(dirname "$0")/.." && pwd)/modules/sleeper/cybergirl-figure.png"
[[ -n "$src" || ! -f "$ours" ]] || src="$ours"
if [[ -z "$src" ]]; then
    downloads="$(xdg-user-dir DOWNLOAD 2>/dev/null || true)"
    [[ -d "$downloads" ]] || downloads="$HOME/Downloads"
    src="$(find "$downloads" -maxdepth 1 -type f -name 'cybergirl-figure*.png' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -n1 | cut -d' ' -f2-)"
    [[ -n "$src" ]] || { echo "[!] no cybergirl-figure.png in $downloads: download it first, or give its path" >&2; exit 1; }
fi
[[ -f "$src" ]] || { echo "[!] no such file: $src" >&2; exit 1; }
# a PNG, 1023 px wide, 8 bits, plain RGB: anything else would be read as nonsense
head="$(od -An -tx1 -N26 -- "$src" | tr -d ' \n')"
if [[ "${head:0:16}" != 89504e470d0a1a0a || "${head:32:8}" != 000003ff || "${head:48:4}" != 0802 ]]; then
    echo "[!] not the cybergirl's figure: $src" >&2; exit 1
fi
mkdir -p "$dir"
rm -f -- "$dest.ok"
install -m 600 -- "$src" "$dest.part" && mv -f -- "$dest.part" "$dest"
date +%s > "$dest.ok"
echo "She is in place. Choose CYBERGIRL in Settings › Desktop › Ash figure, then stir the bottom of the desktop with the pointer."
