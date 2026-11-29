#!/usr/bin/env bash
# Chameleon · tools/song-id.sh — name the song playing now. Records 8 s of system audio (pw-record from the
# default sink's monitor) and asks songrec, which sends an audio fingerprint (not the audio) to Shazam.
# Prints {"title":…,"artist":…} ; exit 3 = songrec missing, 4 = no match.
set -uo pipefail
command -v songrec >/dev/null 2>&1 || { echo "Song ID needs songrec (sudo pacman -S songrec)" >&2; exit 3; }
F="$(mktemp -t chameleon-song.XXXXXX.wav)"; trap 'rm -f "$F"' EXIT
timeout 8 pw-record -P '{ stream.capture.sink = true }' "$F" 2>/dev/null
OUT="$(timeout 20 songrec audio-file-to-recognized-song "$F" 2>/dev/null)"
python3 -I -c '
import json, sys
try: t = json.loads(sys.argv[1]).get("track") or {}
except ValueError: t = {}
if not t: sys.exit(4)
print(json.dumps({"title": t.get("title", "?"), "artist": t.get("subtitle", "")}))' "$OUT"
