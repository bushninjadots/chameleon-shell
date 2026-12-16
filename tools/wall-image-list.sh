#!/usr/bin/env bash
# wall-image-list.sh [DIR] — NUL-delimited paths for supported wallpaper images.
set -uo pipefail
DIR="${1:-$HOME/Pictures/Wallpapers}"

find -L "$DIR" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o ! -name '*.*' \) -print0 2>/dev/null | while IFS= read -r -d '' path; do
    name=${path##*/}
    lower=${name,,}
    case "$lower" in
        *.jpg|*.jpeg|*.png|*.webp) printf '%s\0' "$path"; continue ;;
        *.*) continue ;;
    esac
    mime=$(file --brief --mime-type -- "$path" 2>/dev/null) || continue
    case "$mime" in
        image/jpeg|image/png|image/webp) printf '%s\0' "$path" ;;
    esac
done
