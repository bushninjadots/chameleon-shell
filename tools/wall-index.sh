#!/usr/bin/env bash
# Chameleon · tools/wall-index.sh DIR — index wallpapers for the switcher's NEWEST / COLOR sorting.
# Cache: ~/.cache/chameleon/wallpapers.tsv  →  path <TAB> mtime <TAB> hue <TAB> sat <TAB> light   (HSL 0..1)
# Incremental: only files that are new or changed since the last run get decoded (ImageMagick, 1x1 average
# colour of a 64px decode — fast even on big JPEGs). Runs 4 decodes in parallel; prints "N/TOTAL" progress lines.
# Each decoded row is appended to the cache at once: an interrupted run keeps its work, and the switcher's
# COLOR order fills in while it runs. Leftover rows from a crashed run are deduplicated on the next start.
set -uo pipefail
DIR="${1:-$HOME/Pictures/Wallpapers}"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/chameleon/wallpapers.tsv"
mkdir -p "$(dirname "$CACHE")"; touch "$CACHE"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

find -L "$DIR" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) -printf '%p\t%T@\n' 2>/dev/null | sort > "$TMP/now"
# keep cached rows whose path+mtime still match; the rest need decoding
# (FILENAME, not NR==FNR: that trick breaks when the first file is empty, e.g. the very first run)
awk -F'\t' -v A="$TMP/now" 'FILENAME == A { m[$1]=$2; next } ($1 in m) && (m[$1]==$2)' "$TMP/now" "$CACHE" > "$TMP/keep"
awk -F'\t' -v A="$TMP/keep" 'FILENAME == A { k[$1]=1; next } !($1 in k)' "$TMP/keep" "$TMP/now" > "$TMP/todo"
total=$(wc -l < "$TMP/now"); todo=$(wc -l < "$TMP/todo"); done0=$((total - todo))
echo "$done0/$total"
# rewrite the cache as just the still-valid rows (atomic), then append new rows to it directly
cp "$TMP/keep" "$CACHE.tmp" && mv -f "$CACHE.tmp" "$CACHE"
if (( todo > 0 )); then
  export LC_ALL=C
  # one line per file: path mtime h s l
  cut -f1,2 "$TMP/todo" | xargs -d '\n' -P 4 -I{} sh -c '
      p="${1%%	*}"; t="${1##*	}"
      hsl=$(timeout 20 magick -define jpeg:size=64x64 "$p" -delete "1--1" -resize "1x1!" -colorspace HSL -format "%[fx:u.r] %[fx:u.g] %[fx:u.b]" info: 2>/dev/null) || hsl="0 0 0"
      set -- $hsl
      printf "%s\t%s\t%s\t%s\t%s\n" "$p" "$t" "${1:-0}" "${2:-0}" "${3:-0}"' _ {} \
  | while IFS= read -r line; do printf '%s\n' "$line" >> "$CACHE"; done0=$((done0 + 1)); (( done0 % 50 == 0 )) && echo "$done0/$total"; done
fi
sort -u -t "$(printf '\t')" -k1,1 "$CACHE" > "$CACHE.tmp" && mv -f "$CACHE.tmp" "$CACHE"
echo "$total/$total"
