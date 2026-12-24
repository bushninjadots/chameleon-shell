#!/usr/bin/env bash
# Chameleon · tools/make-panels.sh <layout> <output> <img1> <img2> [img3 ...] [options]
# Joins 2 to 6 pictures into one wallpaper at monitor resolution. The layouts and options are listed by --help; the work is
# done by make-panels.py beside this file.
exec python3 "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/make-panels.py" "$@"
