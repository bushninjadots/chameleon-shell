#!/usr/bin/env bash
# Chameleon · tools/lens.sh region | file PATH | web FILE — read text and QR codes from a screen region, on this machine.
#   region → slurp + grim to a temp PNG, zbarimg (QR/barcodes) + tesseract (OCR); prints
#            {"file":…,"qr":[…],"ocr":[…lines]}; exit 1 = cancelled, 3 = tools missing
#   file   → the same on an existing image (the capture toast's LENS action)
#   web    → copies FILE to the clipboard and opens lens.google.com; nothing is uploaded until you paste it there
set -uo pipefail
case "${1:-region}" in
  web)
    [[ -f "${2:-}" ]] || exit 2
    wl-copy --type image/png <"$2"
    exec setsid -f xdg-open "https://lens.google.com/" >/dev/null 2>&1 ;;
  region|file)
    command -v zbarimg >/dev/null || { echo "Lens needs zbar (QR) — sudo pacman -S zbar" >&2; exit 3; }
    if [[ "$1" == file ]]; then F="${2:-}"; [[ -f "$F" ]] || exit 2
    else
      G="$(slurp -b 11121499 -c ff4d29ff -w 1 2>/dev/null)"; [[ -z "$G" ]] && exit 1
      F="$(mktemp -t chameleon-lens.XXXXXX.png)"
      grim -g "$G" "$F" || exit 2
    fi
    QR="$(timeout 5 zbarimg --raw -q "$F" 2>/dev/null)"
    OCR=""; WARN=""
    if tesseract --list-langs 2>/dev/null | grep -qx eng; then OCR="$(timeout 15 tesseract "$F" - 2>/dev/null)"
    else WARN="OCR needs English data: sudo pacman -S tesseract-data-eng"; fi
    python3 -I -c 'import json,sys; f,q,o,w=sys.argv[1:5]; print(json.dumps({"file":f,"qr":[l for l in q.splitlines() if l.strip()],"ocr":[l.strip() for l in o.splitlines() if l.strip()][:40],"warn":w}))' "$F" "$QR" "$OCR" "$WARN" ;;
  *) echo "usage: lens.sh region | web FILE" >&2; exit 2 ;;
esac
