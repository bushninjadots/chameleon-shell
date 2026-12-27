#!/usr/bin/env bash
# Chameleon · tools/ink-ground.sh <monitor> — a picture of one screen for the ink of the Inkform launcher; prints its path.
# It goes to the user's runtime folder, which is memory and not disk, and the launcher removes it as soon as it has read it:
#   tools/ink-ground.sh --remove <path>
set -euo pipefail
dir="${XDG_RUNTIME_DIR:?no runtime folder}"
if [[ "${1:-}" == --remove ]]; then
    file="${2:-}"
    [[ "${file%/*}" == "$dir" && "${file##*/}" =~ ^chameleon-ink\.[[:alnum:]]{6}\.ppm$ ]] && rm -f -- "$file"
    exit 0
fi
[[ -n "${1:-}" ]] || { echo "usage: ink-ground.sh <monitor>" >&2; exit 64; }
rm -f -- "$dir"/chameleon-ink.??????.ppm          # one that a crash left behind
file="$(mktemp "$dir/chameleon-ink.XXXXXX.ppm")"  # only the user can read it
trap 'rm -f -- "$file"' EXIT
# grim writes to the file that is open here, never by its name: when the launcher closes and stops this script halfway,
# a grim that is still busy cannot bring the removed picture back
grim -t ppm -o "$1" - >"$file"
printf '%s\n' "$file"
trap - EXIT
