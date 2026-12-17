#!/usr/bin/env bash
# wall-thumb-lib.sh — shared lookup for the cached filmstrip thumbnail of a wallpaper path.
# Thumbnails live at ~/.cache/chameleon/thumbs/<md5 of path>.jpg (written by tools/wall-thumbs.py);
# they are 320x180 JPEGs, cheap enough for instant swatches, luminance probes and Matugen colour seeds.

wall_thumb_for() {
    local p="${1:-}" candidate h t
    [[ -n "$p" ]] || return 1
    for candidate in "$p" "$(readlink -f -- "$p" 2>/dev/null || true)"; do
        [[ -n "$candidate" ]] || continue
        h=$(printf '%s' "$candidate" | md5sum | cut -c1-32)
        t="${HOME}/.cache/chameleon/thumbs/${h}.jpg"
        if [[ -f "$t" ]]; then
            printf '%s' "$t"
            return 0
        fi
    done
    return 1
}
