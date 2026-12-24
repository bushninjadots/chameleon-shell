#!/usr/bin/env bash
# sleeper-install.sh — put the Sleeper's figure (the places of his grains, one PNG) where the shell and the lock read it.
# The figure is made from somebody's artwork, so it is not in this repo.
#   tools/sleeper-install.sh [file.png]   default: the newest ~/Downloads/sleeper-figure*.png
#   tools/sleeper-install.sh --remove
# Figures from pictures of your own: Wallpaper Studio › Ash figure (tools/sleeper-figure.py).
# He shows up at once: nothing has to be restarted. Exit: 0 ok, 1 no usable file, 2 usage.
set -euo pipefail
dir="${XDG_DATA_HOME:-$HOME/.local/share}/chameleon"
dest="$dir/sleeper-figure.png"
case "${1:-}" in
    --remove) # a figure of your own (tools/sleeper-figure.py) stays the one that shows
        grep -Eq '"id": *"[a-z0-9-]+"' "$dest.ok" 2>/dev/null && ! grep -q '"id": *"original"' "$dest.ok" || rm -f -- "$dest.ok"
        rm -f -- "$dest"; echo "The Sleeper is gone."; exit 0 ;;
    -*) echo "usage: $0 [file.png | --remove]" >&2; exit 2 ;;
esac
src="${1:-}"
if [[ -z "$src" ]]; then
    downloads="$(xdg-user-dir DOWNLOAD 2>/dev/null || true)"
    [[ -d "$downloads" ]] || downloads="$HOME/Downloads"
    src="$(find "$downloads" -maxdepth 1 -type f -name 'sleeper-figure*.png' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -n1 | cut -d' ' -f2-)"
    [[ -n "$src" ]] || { echo "[!] no sleeper-figure.png in $downloads: download it first, or give its path" >&2; exit 1; }
fi
[[ -f "$src" ]] || { echo "[!] no such file: $src" >&2; exit 1; }
# a PNG, 1024 px wide, 8 bits, plain RGB: anything else would be read as nonsense
head="$(od -An -tx1 -N26 -- "$src" | tr -d ' \n')"
if [[ "${head:0:16}" != 89504e470d0a1a0a || "${head:32:8}" != 00000400 || "${head:48:4}" != 0802 ]]; then
    echo "[!] not a Sleeper figure: $src" >&2; exit 1
fi
mkdir -p "$dir"
rm -f -- "$dest.ok"
install -m 600 -- "$src" "$dest.part" && mv -f -- "$dest.part" "$dest"
date +%s > "$dest.ok"
echo "The Sleeper is in place. Stir the bottom of the desktop with the pointer."
