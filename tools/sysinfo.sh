#!/usr/bin/env bash
# sysinfo.sh — fastfetch facts for the Bento SYSTEM card (services/SysInfoService.qml).
#   sysinfo.sh json  -> fastfetch JSON (OS, host, kernel, uptime, packages, WM, display, CPU, GPU, memory, disk)
#   sysinfo.sh logo  -> the small distro logo as plain text
# Exit 3 when fastfetch is not installed.
set -euo pipefail
command -v fastfetch >/dev/null 2>&1 || { echo "[!] install fastfetch for the SYSTEM card" >&2; exit 3; }
case "${1:-json}" in
  json) exec fastfetch --format json -s OS:Host:Kernel:Uptime:Packages:WM:Display:CPU:GPU:Memory:Disk ;;
  logo) exec fastfetch --pipe --logo small -s none ;;
  *) exit 2 ;;
esac
