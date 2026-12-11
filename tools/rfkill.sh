#!/usr/bin/env bash
# Chameleon · tools/rfkill.sh status|on|off — airplane mode: every radio soft-blocked through rfkill.
#   status → one JSON line {"airplane":bool,"hard":bool}: airplane = every radio soft-blocked, hard = a hardware switch is off
#   on     → block every radio;   off → unblock every radio (then prints status)
# Exit 3 when rfkill is missing (util-linux), 2 on bad arguments.
set -uo pipefail
command -v rfkill >/dev/null || { echo "[!] rfkill missing (install util-linux)" >&2; exit 3; }
status() {
  local soft=() hard=0 n=0 blocked=0 s h
  while read -r s h; do
    [[ -z "$s" ]] && continue
    n=$((n + 1)); [[ $s == blocked ]] && blocked=$((blocked + 1)); [[ $h == blocked ]] && hard=1
  done < <(rfkill -n -o SOFT,HARD 2>/dev/null)
  local air=false; ((n > 0 && blocked == n)) && air=true
  local hw=false; ((hard)) && hw=true
  printf '{"airplane":%s,"hard":%s}\n' "$air" "$hw"
}
case "${1:-status}" in
  status) status ;;
  on)  rfkill block all || { echo "[!] rfkill block failed" >&2; exit 1; }; status ;;
  off) rfkill unblock all || { echo "[!] rfkill unblock failed" >&2; exit 1; }; status ;;
  *) echo "usage: rfkill.sh status|on|off" >&2; exit 2 ;;
esac
