#!/usr/bin/env bash
# Chameleon · tools/capture-probe.sh — which capture tools exist, as one JSON line for CaptureService.
have() { command -v "$1" >/dev/null 2>&1 && echo true || echo false; }
# OCR needs the English data too (tesseract-data-eng), not just the binary
ocr() { tesseract --list-langs 2>/dev/null | grep -qx eng && echo true || echo false; }
printf '{"recorder":%s,"songrec":%s,"ocr":%s,"qr":%s,"editor":%s}\n' \
  "$(have gpu-screen-recorder)" "$(have songrec)" "$(ocr)" "$(have zbarimg)" "$(have satty)"
