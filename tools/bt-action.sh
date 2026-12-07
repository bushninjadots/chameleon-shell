#!/usr/bin/env bash
# bt-action.sh [pair <mac> | remove <mac> | scan [seconds]] — Bluetooth pair+trust+connect, forget, and scan helper.
set -u

cmd="${1:-}"
case "$cmd" in
  pair)
    mac="${2:-}"
    if [ -z "$mac" ]; then
      echo "missing mac address" >&2
      exit 2
    fi
    out="$(timeout 30 bluetoothctl <<EOF 2>&1
agent NoInputNoOutput
default-agent
pair $mac
trust $mac
connect $mac
quit
EOF
)"
    rc=$?
    if [ "$rc" -eq 124 ]; then
      echo "pairing timed out" >&2
      exit 1
    fi
    if [ "$rc" -ne 0 ] || printf '%s\n' "$out" | grep -qiE 'Failed to pair|Failed to connect|not available'; then
      printf '%s\n' "$out" >&2
      exit 1
    fi
    info="$(bluetoothctl info "$mac" 2>&1)"
    if ! printf '%s\n' "$info" | grep -q 'Paired: yes'; then
      echo "pairing did not complete — put the device in pairing mode and try again" >&2
      exit 1
    fi
    if ! printf '%s\n' "$info" | grep -q 'Connected: yes'; then
      echo "paired, but connection failed — turn the device on and try again" >&2
      exit 1
    fi
    ;;
  remove)
    mac="${2:-}"
    if [ -z "$mac" ]; then
      echo "missing mac address" >&2
      exit 2
    fi
    out="$(bluetoothctl remove "$mac" 2>&1)"
    rc=$?
    if [ "$rc" -ne 0 ] || printf '%s\n' "$out" | grep -qi 'Failed to remove'; then
      printf '%s\n' "$out" >&2
      exit 1
    fi
    ;;
  scan)
    dur="${2:-10}"
    case "$dur" in
      ''|*[!0-9]*) dur=10 ;;
    esac
    [ "$dur" -lt 2 ] && dur=2
    [ "$dur" -gt 30 ] && dur=30
    exec bluetoothctl --timeout "$dur" scan on
    ;;
  *)
    echo "usage: $0 {pair <mac>|remove <mac>|scan [seconds]}" >&2
    exit 2
    ;;
esac
