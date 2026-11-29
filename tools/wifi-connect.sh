#!/usr/bin/env bash
# wifi-connect.sh SSID — connect to a WPA network without putting the passphrase in argv.
# The passphrase is read from stdin (first line, from NetworkService) and piped to `nmcli --ask`:
# /proc/<pid>/cmdline shows only the SSID, never the secret. Empty password = open network.
set -u
ssid="${1:-}"
[ -n "$ssid" ] || { echo "[!] wifi-connect: no SSID given" >&2; exit 2; }
command -v nmcli >/dev/null 2>&1 || { echo "[!] wifi-connect: nmcli not found" >&2; exit 3; }

IFS= read -r pass || pass=""
if [ -z "$pass" ]; then
    exec nmcli device wifi connect "$ssid"
fi

# setsid keeps nmcli off the caller's controlling terminal so --ask reads the pipe, not /dev/tty.
# timeout bounds a second prompt (drained pipe is not a reliable abort) and kills the whole nmcli child.
command -v setsid >/dev/null 2>&1 && setsid --wait true >/dev/null 2>&1 ||
    { echo "[!] wifi-connect: setsid with --wait is required" >&2; exit 3; }
command -v timeout >/dev/null 2>&1 ||
    { echo "[!] wifi-connect: timeout is required" >&2; exit 3; }
printf '%s\n' "$pass" | setsid --wait timeout --kill-after=2s 30s nmcli --ask device wifi connect "$ssid"
