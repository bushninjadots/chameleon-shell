#!/usr/bin/env bash
# telemetry-probe.sh — the Bento telemetry card's slow facts, one JSON line (services/SystemStats.qml, every 4 s while
# the card is shown, every 10 s for the desktop widget): {"gpu":<busy % or -1>,"mhz":<avg core clock>,"disk":{"used":B,"size":B},"top":[{"name":"…","cpu":%,"mem":%},…]}
# top's second sample (0.4 s apart) gives current CPU use, not the since-start average ps reports.
set -uo pipefail
gpu=-1
for f in /sys/class/drm/card*/device/gpu_busy_percent; do
  [ -r "$f" ] && { gpu=$(<"$f"); break; }
done
# read by the shell itself where it can: this runs all day, and every program started costs more than the reading
sum=0 n=0
for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq; do
  { read -r khz <"$f"; } 2>/dev/null && { sum=$((sum + khz)); n=$((n + 1)); }
done
mhz=$((n ? sum / n / 1000 : 0))
used=0 size=0
{ read -r _ && read -r used size; } < <(df -B1 --output=used,size / 2>/dev/null) || true
top_json=""
if command -v top >/dev/null 2>&1; then
  top_json=$(top -b -n 2 -d 0.4 -o %CPU -w 256 2>/dev/null | awk '
    /^ *PID +USER/ { block++; next }
    block == 2 && NF >= 12 && $12 != "top" && n < 4 {
      name = $12; gsub(/[^A-Za-z0-9._+ -]/, "", name)
      cpu = $9; mem = $10; gsub(/,/, ".", cpu); gsub(/,/, ".", mem)
      printf "%s{\"name\":\"%s\",\"cpu\":%s,\"mem\":%s}", (n ? "," : ""), name, cpu + 0, mem + 0
      n++
    }')
fi
printf '{"gpu":%s,"mhz":%s,"disk":{"used":%s,"size":%s},"top":[%s]}\n' "${gpu:- -1}" "${mhz:-0}" "${used:-0}" "${size:-0}" "$top_json"
