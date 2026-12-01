#!/usr/bin/env bash
# Chameleon · tools/lens.sh — region stills, local reading, and the Google Lens hand-off.
#   capture                    → slurp + grim, prints a temp PNG (CLI fallback; the shell uses lens-capture.sh)
#   crop SRC X Y W H           → prints a cropped temp PNG
#   copy SRC X Y W H           → cropped straight to the Wayland clipboard
#   edit SRC X Y W H           → cropped into satty
#   search SRC X Y W H         → crop, upload, open Google Lens on the uploaded image
#   google FILE                → uploads FILE, opens Google Lens on it
#   region                     → capture + read (slurp); prints {"file","qr","ocr","warn"}; exit 1 cancelled
#   file PATH                  → the same read on an existing image (local QR + OCR); exit 3 = tools missing
#   web FILE                   → copies FILE to the clipboard and opens lens.google.com (paste it yourself)
# Google Lens needs a public URL, so `search`/`google` upload the crop to uguu.se; nothing is uploaded by
# `capture`, `crop`, `copy`, `edit`, `region`, `file` or `web`.
set -uo pipefail

crop_to() { # SRC X Y W H DST
    magick "$1" -crop "${4}x${5}+${2}+${3}" +repage "$6" 2>/dev/null
}

upload_and_open() { # FILE
    local url
    url="$(curl -sf -F "files[]=@$1" https://uguu.se/upload | jq -r '.files[0].url // empty')"
    [[ -n "$url" ]] || { echo "LENS UPLOAD FAILED" >&2; return 4; }
    setsid -f xdg-open "https://lens.google.com/uploadbyurl?url=$url" >/dev/null 2>&1
    printf '%s\n' "$url"
}

case "${1:-region}" in
  web)
    [[ -f "${2:-}" ]] || exit 2
    wl-copy --type image/png <"$2"
    exec setsid -f xdg-open "https://lens.google.com/" >/dev/null 2>&1 ;;
  google)
    [[ -f "${2:-}" ]] || exit 2
    upload_and_open "$2" ;;
  crop|copy|edit|search)
    SRC="${2:-}"; X="${3:-0}"; Y="${4:-0}"; W="${5:-0}"; H="${6:-0}"
    [[ -f "$SRC" ]] || exit 2
    [[ "$W" =~ ^[0-9]+$ && "$H" =~ ^[0-9]+$ && "$W" -gt 0 && "$H" -gt 0 ]] || exit 2
    F="$(mktemp -t chameleon-lens-crop.XXXXXX.png)"
    crop_to "$SRC" "$X" "$Y" "$W" "$H" "$F" || { rm -f "$F"; exit 2; }
    case "$1" in
      crop) printf '%s\n' "$F" ;;
      copy) wl-copy --type image/png <"$F"; rm -f "$F" ;;
      edit) exec "$(dirname "$0")/edit-capture.sh" "$F" "${F%.png}-edit.png" ;;
      search) upload_and_open "$F" ;;
    esac ;;
  capture)
    # slurp waits for stdin EOF before mapping its overlay: never give it an open pipe
    G="$(slurp -b 11121499 -c ff4d29ff -w 1 </dev/null 2>/dev/null)"; [[ -z "$G" ]] && exit 1
    F="$(mktemp -t chameleon-lens.XXXXXX.png)"
    grim -g "$G" "$F" || exit 2
    printf '%s\n' "$F" ;;
  region|file)
    command -v zbarimg >/dev/null || { echo "Lens needs zbar (QR) — sudo pacman -S zbar" >&2; exit 3; }
    if [[ "$1" == file ]]; then F="${2:-}"; [[ -f "$F" ]] || exit 2
    else
      # slurp waits for stdin EOF before mapping its overlay: never give it an open pipe
      G="$(slurp -b 11121499 -c ff4d29ff -w 1 </dev/null 2>/dev/null)"; [[ -z "$G" ]] && exit 1
      F="$(mktemp -t chameleon-lens.XXXXXX.png)"
      grim -g "$G" "$F" || exit 2
    fi
    QR="$(timeout 5 zbarimg --raw -q "$F" 2>/dev/null)"
    OCR=""; WARN=""
    if tesseract --list-langs 2>/dev/null | grep -qx eng; then OCR="$(timeout 15 tesseract "$F" - 2>/dev/null)"
    else WARN="OCR needs English data: sudo pacman -S tesseract-data-eng"; fi
    python3 -I -c 'import json,sys; f,q,o,w=sys.argv[1:5]; print(json.dumps({"file":f,"qr":[l for l in q.splitlines() if l.strip()],"ocr":[l.strip() for l in o.splitlines() if l.strip()][:40],"warn":w}))' "$F" "$QR" "$OCR" "$WARN" ;;
  *) echo "usage: lens.sh capture | crop | copy | edit | search SRC X Y W H | google FILE | region | file PATH | web FILE" >&2; exit 2 ;;
esac
