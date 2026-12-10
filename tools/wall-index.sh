#!/usr/bin/env bash
# Chameleon · tools/wall-index.sh DIR — index wallpapers for the switcher's NEWEST / COLOR sorting.
# Cache: ~/.cache/chameleon/wallpapers.tsv  →  path <TAB> mtime <TAB> hue <TAB> sat <TAB> light   (HSL 0..1)
# Incremental: only new/changed files are decoded (ImageMagick, 1×1 average colour of a 64px decode).
# Four decodes run in parallel; progress is printed as N/TOTAL.
# A complete replacement is staged in a unique temp file and atomically published after all rows are ready.
set -uo pipefail
DIR="${1:-$HOME/Pictures/Wallpapers}"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/chameleon/wallpapers.tsv"
mkdir -p "$(dirname "$CACHE")"
# The switcher and Studio may both request an index; serialize the cache read/modify/write.
exec 9>"$CACHE.lock"
flock -x 9
if [[ ! -e "$CACHE" ]]; then
  INIT_TMP="$(mktemp "${CACHE}.init.XXXXXX")"
  if ! mv -f "$INIT_TMP" "$CACHE"; then rm -f "$INIT_TMP"; exit 1; fi
fi
TMP="$(mktemp -d)"
CACHE_TMP="$(mktemp "${CACHE}.tmp.XXXXXX")"
SORT_TMP="$(mktemp "${CACHE}.sort.XXXXXX")"
trap 'rm -rf "$TMP"; rm -f "$CACHE_TMP" "$SORT_TMP"' EXIT

find -L "$DIR" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) -printf '%p\t%T@\n' 2>/dev/null | sort > "$TMP/now"
# keep cached rows whose path+mtime still match; the rest need decoding
# (FILENAME, not NR==FNR: that trick breaks when the first file is empty, e.g. the very first run)
awk -F'\t' -v A="$TMP/now" 'FILENAME == A { m[$1]=$2; next } ($1 in m) && (m[$1]==$2)' "$TMP/now" "$CACHE" > "$TMP/keep"
awk -F'\t' -v A="$TMP/keep" 'FILENAME == A { k[$1]=1; next } !($1 in k)' "$TMP/keep" "$TMP/now" > "$TMP/todo"
total=$(wc -l < "$TMP/now"); todo=$(wc -l < "$TMP/todo"); done0=$((total - todo))
echo "$done0/$total"
# Build a complete replacement away from the visible cache, then publish it atomically.
cp "$TMP/keep" "$CACHE_TMP"
if (( todo > 0 )); then
  export LC_ALL=C
  # one line per file: path mtime h s l
  cut -f1,2 "$TMP/todo" | xargs -d '\n' -P 4 -I{} sh -c '
      p="${1%%	*}"; t="${1##*	}"
      hsl=$(timeout 20 magick -define jpeg:size=64x64 "$p" -delete "1--1" -resize "1x1!" -colorspace HSL -format "%[fx:u.r] %[fx:u.g] %[fx:u.b]" info: 2>/dev/null) || hsl="0 0 0"
      set -- $hsl
      printf "%s\t%s\t%s\t%s\t%s\n" "$p" "$t" "${1:-0}" "${2:-0}" "${3:-0}"' _ {} \
  | while IFS= read -r line; do printf '%s\n' "$line" >> "$CACHE_TMP"; done0=$((done0 + 1)); (( done0 % 50 == 0 )) && echo "$done0/$total"; done
fi
sort -u -t "$(printf '\t')" -k1,1 "$CACHE_TMP" > "$SORT_TMP"
mv -f "$SORT_TMP" "$CACHE"
echo "$total/$total"
