#!/usr/bin/env bash
# pick-image.sh [avatar|banner] — opens a native file picker without inline sh -c in QML.
# Prints the chosen image path to stdout and exits 0; exits 1 on cancel, 3 if no dialog tool exists.
set -u
kind="${1:-image}"
title="Select ${kind} image"
start_dir="${HOME}/Pictures"
[ -d "$start_dir" ] || start_dir="$HOME"

if command -v zenity >/dev/null 2>&1; then
    exec zenity --file-selection \
        --title="$title" \
        --filename="${start_dir}/" \
        --file-filter="Images | *.png *.jpg *.jpeg *.webp *.avif *.PNG *.JPG *.JPEG *.WEBP"
elif command -v kdialog >/dev/null 2>&1; then
    exec kdialog --getopenfilename "$start_dir" "Images (*.png *.jpg *.jpeg *.webp *.avif)" --title "$title"
fi

echo "[!] Neither zenity nor kdialog found" >&2
exit 3
