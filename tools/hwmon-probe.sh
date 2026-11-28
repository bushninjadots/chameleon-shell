#!/usr/bin/env bash
set -euo pipefail
for h in /sys/class/hwmon/hwmon*; do
  [ -r "$h/name" ] || continue
  case "$(cat "$h/name")" in
    k10temp|coretemp|zenpower)
      if [ -r "$h/temp1_input" ]; then
        printf '%s\n' "$h/temp1_input"
        exit 0
      fi
      ;;
  esac
done
printf '%s\n' "/sys/class/thermal/thermal_zone0/temp"
