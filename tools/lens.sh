#!/usr/bin/env bash
# Chameleon · tools/lens.sh — region stills, local reading, and the Google Lens hand-off.
#   capture                    → slurp + grim, prints a temp PNG (CLI fallback; the shell uses lens-capture.sh)
#   crop SRC X Y W H           → prints a cropped temp PNG
#   copy SRC X Y W H           → cropped straight to the Wayland clipboard
#   edit SRC X Y W H           → cropped into satty
#   search SRC X Y W H         → crop, upload to Google Lens, open the results
#   google FILE                → uploads FILE to Google Lens, opens the results
#   region                     → capture + read (slurp); prints {"file","qr","ocr","warn"}; exit 1 cancelled
#   file PATH                  → the same read on an existing image (local QR + OCR); exit 3 = tools missing
#   google-own FILE            → the same, then removes FILE when it is one of our temp crops (below)
#   remove FILE                → removes FILE, only when it is one of our temp crops
#   sweep                      → removes our temp captures older than an hour (left by a crash)
#   web FILE                   → copies FILE to the clipboard and opens lens.google.com (paste it yourself)
# `search`/`google` send the crop straight to Google Lens (lens.google.com/v3/upload) and open the results page
# Google answers with; no other host sees it. If that upload fails, the crop goes to the clipboard and
# lens.google.com opens for a paste instead. Nothing is uploaded by `capture`, `crop`, `copy`, `edit`, `region`,
# `file` or `web`.
# Our temp captures are chameleon-lens*.png directly in $TMPDIR (/tmp). Whoever asks for a `crop` or `capture` owns the
# printed file and removes it; anything else, such as a screenshot in ~/Pictures, is never deleted here.
set -uo pipefail
umask 077
owned=""
trap 'if [[ -n "$owned" ]]; then rm -f -- "$owned"; fi' EXIT
allocate() {
    owned="$(mktemp -t "$1.XXXXXX.png")" || exit 2
    F="$owned"
}

ours() { # FILE — a temp capture this shell made: the exact name pattern, a plain file, and yours
    [[ "${1%/*}" == "${TMPDIR:-/tmp}" && "${1##*/}" =~ ^chameleon-lens(-crop)?\.[[:alnum:]]{6}\.png$ && -f "$1" && ! -L "$1" && -O "$1" ]]
}

crop_to() { # SRC X Y W H DST
    magick "$1" -crop "${4}x${5}+${2}+${3}" +repage "$6" 2>/dev/null
}

UA="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36"
upload_and_open() { # FILE — Google replies 303 with the results URL for this image
    local url
    url="$(curl -s -o /dev/null -w '%{redirect_url}' --max-time 20 -A "$UA" \
        -F "encoded_image=@$1;type=image/png" "https://lens.google.com/v3/upload?hl=en")"
    if [[ "$url" != https://*.google.com/* ]]; then
        # upload refused or offline: paste route, nothing leaves the machine until the user pastes
        wl-copy --type image/png <"$1"
        setsid -f "$(dirname "$0")/app-run.sh" xdg-open "https://lens.google.com/" >/dev/null 2>&1
        echo "LENS UPLOAD FAILED: copied the crop, paste it into Google Lens" >&2
        return 4
    fi
    setsid -f "$(dirname "$0")/app-run.sh" xdg-open "$url" >/dev/null 2>&1
    printf '%s\n' "$url"
}

case "${1:-region}" in
  web)
    [[ -f "${2:-}" ]] || exit 2
    wl-copy --type image/png <"$2"
    exec setsid -f "$(dirname "$0")/app-run.sh" xdg-open "https://lens.google.com/" >/dev/null 2>&1 ;;
  google|google-own)
    [[ -f "${2:-}" ]] || exit 2
    if [[ "$1" == google-own ]] && ours "$2"; then owned="$2"; fi
    upload_and_open "$2" ;;
  remove) if ours "${2:-}"; then rm -f -- "$2"; fi ;;
  sweep)
    find "${TMPDIR:-/tmp}" -maxdepth 1 -type f -user "$(id -u)" -mmin +60 \
        -regextype posix-extended -regex '.*/chameleon-lens(-crop|-screen)?\.[[:alnum:]]{6}\.png' -delete 2>/dev/null ;;
  crop|copy|edit|search)
    SRC="${2:-}"; X="${3:-0}"; Y="${4:-0}"; W="${5:-0}"; H="${6:-0}"
    [[ -f "$SRC" ]] || exit 2
    [[ "$W" =~ ^[0-9]+$ && "$H" =~ ^[0-9]+$ && "$W" -gt 0 && "$H" -gt 0 ]] || exit 2
    allocate chameleon-lens-crop
    crop_to "$SRC" "$X" "$Y" "$W" "$H" "$F" || exit 2
    case "$1" in
      crop) printf '%s\n' "$F" && owned="" ;;
      copy) wl-copy --type image/png <"$F" ;;
      edit)   # the drawing is kept with the other screenshots; without an editor the crop itself is
        dir="${CHAMELEON_SCREENSHOT_DIR:-$HOME/Pictures/Screenshots}"
        mkdir -p "$dir" || exit 2
        out="$dir/lens-$(date +%Y%m%d-%H%M%S).png"
        if ! command -v satty >/dev/null 2>&1; then mv -- "$F" "$out" && owned="" && F="$out"; fi
        "$(dirname "$0")/edit-capture.sh" "$F" "$out" ;;
      search) upload_and_open "$F" ;;
    esac ;;
  capture)
    # slurp waits for stdin EOF before mapping its overlay: never give it an open pipe
    G="$(slurp -b 11121499 -c ff4d29ff -w 1 </dev/null 2>/dev/null)"; [[ -z "$G" ]] && exit 1
    allocate chameleon-lens
    grim -g "$G" "$F" || exit 2
    printf '%s\n' "$F" && owned="" ;;
  region|file)
    command -v zbarimg >/dev/null || { echo "Lens needs zbar (QR) — sudo pacman -S zbar" >&2; exit 3; }
    if [[ "$1" == file ]]; then F="${2:-}"; [[ -f "$F" ]] || exit 2
    else
      # slurp waits for stdin EOF before mapping its overlay: never give it an open pipe
      G="$(slurp -b 11121499 -c ff4d29ff -w 1 </dev/null 2>/dev/null)"; [[ -z "$G" ]] && exit 1
      allocate chameleon-lens
      grim -g "$G" "$F" || exit 2
    fi
    QR="$(timeout 5 zbarimg --raw -q "$F" 2>/dev/null)"
    OCR=""; WARN=""
    if tesseract --list-langs 2>/dev/null | grep -qx eng; then OCR="$(timeout 15 tesseract "$F" - 2>/dev/null)"
    else WARN="OCR needs English data: sudo pacman -S tesseract-data-eng"; fi
    python3 -I -c 'import json,sys; f,q,o,w=sys.argv[1:5]; print(json.dumps({"file":f,"qr":[l for l in q.splitlines() if l.strip()],"ocr":[l.strip() for l in o.splitlines() if l.strip()][:40],"warn":w}))' "$F" "$QR" "$OCR" "$WARN" && owned="" ;;
  *) echo "usage: lens.sh capture | crop | copy | edit | search SRC X Y W H | google FILE | google-own FILE | remove FILE | sweep | region | file PATH | web FILE" >&2; exit 2 ;;
esac
