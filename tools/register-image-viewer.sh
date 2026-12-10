#!/usr/bin/env bash
set -euo pipefail

ROOT="${CHAMELEON_ROOT:-${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/chameleon}"
APPLICATIONS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
DESKTOP_ID="chameleon-wallpaper-studio.desktop"
DESKTOP_FILE="$APPLICATIONS/$DESKTOP_ID"

[[ -f "$ROOT/shell.qml" ]] || { echo "Chameleon shell not found: $ROOT" >&2; exit 1; }
command -v xdg-mime >/dev/null 2>&1 || { echo "xdg-mime is required to set the default image viewer." >&2; exit 1; }
mkdir -p "$APPLICATIONS"
cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=Chameleon Wallpaper Studio
Comment=Browse and preview images in Chameleon
Exec="$ROOT/tools/open-wallpaper-studio.sh" %f
Terminal=false
Categories=Graphics;Viewer;
MimeType=image/avif;image/bmp;image/gif;image/heic;image/heif;image/jpeg;image/jxl;image/png;image/svg+xml;image/tiff;image/vnd.microsoft.icon;image/webp;
EOF

for mime in image/avif image/bmp image/gif image/heic image/heif image/jpeg image/jxl image/png image/svg+xml image/tiff image/vnd.microsoft.icon image/webp; do
    xdg-mime default "$DESKTOP_ID" "$mime"
done

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$APPLICATIONS"
fi
printf 'Registered %s as the default viewer for supported image types.\n' "$DESKTOP_ID"
