#!/usr/bin/env bash
# Chameleon · tools/tz-offset.sh <Area/City|UTC> — print that zone's current UTC offset in minutes (60, -300, 330…).
# Exit 1 = not a zone in /usr/share/zoneinfo (date would silently fall back to UTC, so the file is checked first).
# Called by ChronoService only while layout.clockTimezone is set: on change and hourly (DST).
set -u
z="${1:-}"
[[ "$z" =~ ^[A-Za-z0-9_+-]+(/[A-Za-z0-9_+-]+)*$ && "$z" != *..* ]] || exit 1
[[ -f "/usr/share/zoneinfo/$z" ]] || exit 1
o="$(TZ="$z" date +%z)" || exit 1          # +HHMM / -HHMM
mins=$(( 10#${o:1:2} * 60 + 10#${o:3:2} ))
[[ "${o:0:1}" == "-" ]] && mins=$(( -mins ))
echo "$mins"
