#!/usr/bin/env bash
# wall-thumbs.sh [DIR] — small JPEG thumbnails for the wallpaper switcher filmstrip.
# Cards used to decode the full 2-4K originals (3000+ files, ~10 GB) while scrolling, which starved the glide.
# Writes ~/.cache/chameleon/thumbs/<md5 of the file path>.jpg (320x180, centre crop; QML: Qt.md5(path)), skipping
# thumbnails newer than their source. Runs at idle CPU / IO priority, nproc/2 jobs. Atomic writes (tmp + mv).
# stdout: one JSON line {"dir":…,"count":N}. Exit 3 when ImageMagick (magick) is missing.
set -u
command -v magick >/dev/null 2>&1 || { echo "[!] WALL THUMBS // magick not found (install imagemagick)" >&2; exit 3; }
DIR="${1:-$HOME/Pictures/Wallpapers}"
OUT="$HOME/.cache/chameleon/thumbs"
mkdir -p "$OUT"
export OUT

thumb() {
    local src="$1" hash dst tmp
    hash=$(printf '%s' "$src" | md5sum | cut -c1-32)
    dst="$OUT/$hash.jpg"
    [ "$dst" -nt "$src" ] && return 0
    tmp="$dst.tmp.$$"
    if magick -define jpeg:size=640x360 "$src[0]" -auto-orient -thumbnail '320x180^' -gravity center -extent 320x180 \
        -strip -quality 82 "jpg:$tmp" 2>/dev/null; then
        mv -f "$tmp" "$dst"
    else
        rm -f "$tmp"
    fi
}
export -f thumb

jobs=$(( $(nproc) / 2 )); [ "$jobs" -lt 1 ] && jobs=1
lowprio=(nice -n 19)
command -v ionice >/dev/null 2>&1 && lowprio+=(ionice -c 3)
find -L "$DIR" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) -print0 2>/dev/null \
    | "${lowprio[@]}" xargs -0 -r -P "$jobs" -n 1 bash -c 'thumb "$1"' _
count=$(find "$OUT" -maxdepth 1 -name '*.jpg' | wc -l)
printf '{"dir":"%s","count":%d}\n' "$OUT" "$count"
