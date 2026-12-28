#!/usr/bin/env bash
# Chameleon · tools/check-updates.sh — pending package updates as one JSON line for UpdatesService.
# {"ok":true,"repo":12,"aur":3,"list":["pkg 1.0 -> 1.1",…]}; ok:false + "error" when checkupdates itself fails.
set -uo pipefail
json_list() { python3 -I -c 'import json,sys; print(json.dumps([l for l in sys.stdin.read().splitlines() if l.strip()][:2000]))'; }
command -v checkupdates >/dev/null 2>&1 || { printf '{"ok":false,"repo":0,"aur":0,"list":[],"error":"checkupdates is not installed"}\n'; exit 0; }
REPO="$(timeout 90 checkupdates 2>/dev/null)"; RC=$?
# checkupdates: 0 = updates, 2 = none, anything else = failure (no network, db lock…)
if [[ $RC -ne 0 && $RC -ne 2 ]]; then printf '{"ok":false,"repo":0,"aur":0,"list":[],"error":"checkupdates exit %d"}\n' "$RC"; exit 0; fi
AUR=""
command -v yay >/dev/null 2>&1 && AUR="$(timeout 60 yay -Qua 2>/dev/null)"
NR=$(grep -c . <<<"$REPO"); NA=$(grep -c . <<<"$AUR")
LIST="$(printf '%s\n%s\n' "$REPO" "$AUR" | json_list)"
printf '{"ok":true,"repo":%d,"aur":%d,"list":%s}\n' "$NR" "$NA" "$LIST"
