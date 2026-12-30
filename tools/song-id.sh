#!/usr/bin/env bash
# Chameleon · tools/song-id.sh — name the song playing now. Records 8 s of system audio (pw-record from the
# default sink's monitor) and asks songrec, which sends an audio fingerprint (not the audio) to Shazam.
# Prints {"title":…,"artist":…} ; exit 3 = songrec missing, 4 = no match, 5 = silence, 6 = Shazam can't be reached.
set -uo pipefail
command -v songrec >/dev/null 2>&1 || { echo "Song ID needs songrec (sudo pacman -S songrec)" >&2; exit 3; }
F="$(mktemp -t chameleon-song.XXXXXX.wav)"; trap 'rm -f "$F"' EXIT
timeout 8 pw-record -P '{ stream.capture.sink = true }' "$F" 2>/dev/null
# nothing but zeros after the header: nothing was playing, so there is nothing to ask about
[ -n "$(tail -c +129 "$F" | tr -d '\000' | head -c 1)" ] || exit 5
OUT="$(timeout 20 songrec audio-file-to-recognized-song "$F" 2>/dev/null)" && [ -n "$OUT" ] || exit 6
python3 -I -c '
import json, sys
try: t = json.loads(sys.argv[1]).get("track") or {}
except ValueError: t = {}
if not t: sys.exit(4)
print(json.dumps({"title": t.get("title", "?"), "artist": t.get("subtitle", "")}))' "$OUT"
