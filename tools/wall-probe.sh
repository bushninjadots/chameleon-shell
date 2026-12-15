#!/usr/bin/env bash
# wall-probe.sh — wallpaper folder probes for services/WallpaperService.qml.
#   scan [DIR]       list mtime<TAB>path for supported images (one batch stat, no per-file helper)
#   init             matugen availability, current wallpaper, sort mode
#   sort MODE        persist the sort mode
#   luma PATH        mean luminance 0..1, from the cached thumbnail when present
#   swatch PATH      five-colour swatch (ImageMagick txt output), from the cached thumbnail when present
set -u
STATE_DIR="$HOME/.local/state/chameleon"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=wall-thumb-lib.sh
source "$SCRIPT_DIR/wall-thumb-lib.sh"

probe_source() {
    local p="${1:-}" t
    [[ -n "$p" && -f "$p" ]] || return 1
    if t="$(wall_thumb_for "$p")"; then
        printf '%s' "$t"
    else
        printf '%s' "$p"
    fi
}

case "${1:-}" in
  scan)
    DIR="${2:-$HOME/Pictures/Wallpapers}"
    # Supported extensions in one find with %Ts (epoch seconds) — no per-file stat or shell loop.
    # Hidden trees (e.g. a .git kept inside the wallpaper folder) are pruned.
    find -L "$DIR" \( -name '.*' -prune \) -o -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) -printf '%Ts\t%p\n' 2>/dev/null || true
    # Rare extensionless images: sniff the MIME type, as tools/wall-image-list.sh does.
    while IFS= read -r -d '' path; do
        mime=$(file --brief --mime-type -- "$path" 2>/dev/null) || continue
        case "$mime" in
            image/jpeg|image/png|image/webp)
                modified=$(stat -c '%Y' -- "$path" 2>/dev/null) || continue
                printf '%s\t%s\n' "$modified" "$path"
                ;;
        esac
    done < <(find -L "$DIR" \( -name '.*' -prune \) -o -type f ! -name '*.*' -print0 2>/dev/null)
    ;;
  init)
    command -v matugen >/dev/null 2>&1 && echo yes || echo no
    tr -d '\r\n' < "$STATE_DIR/wallpaper" 2>/dev/null || true
    echo
    tr -d '\r\n' < "$STATE_DIR/wallpaper-sort" 2>/dev/null || true
    echo
    ;;
  sort)
    mkdir -p "$STATE_DIR"
    printf '%s' "${2:-name}" > "$STATE_DIR/wallpaper-sort"
    ;;
  luma)
    src="$(probe_source "${2:-}")" || exit 1
    exec magick -define jpeg:size=64x64 "$src" -delete 1--1 -resize '64x64!' -colorspace Gray -format '%[fx:mean]' info:
    ;;
  swatch)
    src="$(probe_source "${2:-}")" || exit 1
    exec magick -define jpeg:size=200x200 "$src" -delete 1--1 -resize 96x96 -depth 8 -colors 5 -unique-colors txt:-
    ;;
  *)
    exit 2
    ;;
esac
