#!/usr/bin/env bash
# image-details.sh <image> — what a picture says about itself, one "key<TAB>value" per line; empty ones are left out.
set -uo pipefail
command -v magick >/dev/null 2>&1 || exit 1
magick identify -ping -format $'format\t%m, %z bit\nmake\t%[EXIF:Make]\ncamera\t%[EXIF:Model]\nlens\t%[EXIF:LensModel]\nexposure\t%[EXIF:ExposureTime]\naperture\t%[EXIF:FNumber]\niso\t%[EXIF:PhotographicSensitivity]\nfocal\t%[EXIF:FocalLength]\ntaken\t%[EXIF:DateTimeOriginal]\n' -- "${1:?}[0]" 2>/dev/null | awk -F'\t' 'length($2)'
