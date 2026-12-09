#!/usr/bin/env bash
# pick-image.sh [avatar|banner] — opens a native file picker without inline sh -c in QML.
# Prints the chosen image path to stdout and exits 0; exits 1 on cancel, 3 if no dialog tool exists.
set -u
kind="${1:-image}"
title="Select ${kind} image"
start_dir="${HOME}/Pictures"
zen_filter="Images | *.png *.jpg *.jpeg *.webp *.avif *.PNG *.JPG *.JPEG *.WEBP"
kde_filter="Images (*.png *.jpg *.jpeg *.webp *.avif)"
if [ "$kind" = multi ] || [ "$kind" = images ]; then
    title="Select images to add"
    start_dir="${2:-$start_dir}"
    [ -d "$start_dir" ] || start_dir="$HOME"
    if command -v zenity >/dev/null 2>&1; then
        exec zenity --file-selection --multiple --separator=$'\n' --title="$title" --filename="${start_dir}/" --file-filter="$zen_filter"
    elif command -v kdialog >/dev/null 2>&1; then
        exec kdialog --getopenfilename --multiple --separate-output "$start_dir" "$kde_filter" --title "$title"
    fi
    echo "[!] Neither zenity nor kdialog found" >&2
    exit 3
fi
if [ "$kind" = dir ] || [ "$kind" = folder ]; then
    title="${3:-Select wallpaper folder}"
    start_dir="${2:-$start_dir}"
    [ -d "$start_dir" ] || start_dir="$HOME"
    if command -v zenity >/dev/null 2>&1; then
        exec zenity --file-selection --directory --title="$title" --filename="${start_dir}/"
    elif command -v kdialog >/dev/null 2>&1; then
        exec kdialog --getexistingdirectory "$start_dir" --title "$title"
    fi
    echo "[!] Neither zenity nor kdialog found" >&2
    exit 3
fi
if [ "$kind" = calendar ]; then
    title="Select iCalendar file"
    start_dir="${HOME}/Documents"
    zen_filter="Calendar | *.ics *.ICS"
    kde_filter="Calendar (*.ics *.ICS)"
fi
[ -d "$start_dir" ] || start_dir="$HOME"

if command -v zenity >/dev/null 2>&1; then
    exec zenity --file-selection \
        --title="$title" \
        --filename="${start_dir}/" \
        --file-filter="$zen_filter"
elif command -v kdialog >/dev/null 2>&1; then
    exec kdialog --getopenfilename "$start_dir" "$kde_filter" --title "$title"
fi

echo "[!] Neither zenity nor kdialog found" >&2
exit 3
