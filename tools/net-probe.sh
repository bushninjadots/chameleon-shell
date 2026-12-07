#!/usr/bin/env bash
set -u
case "${1:-}" in
  ssid)
    nmcli -t -f ACTIVE,SSID dev wifi list --rescan no 2>/dev/null | sed -n 's/^yes://p' | head -n1
    echo '---'
    nmcli -t -f TYPE,NAME connection show --active 2>/dev/null
    ;;
  bt)
    bluetoothctl show 2>/dev/null | grep -m1 'Powered:'
    echo '---'
    bluetoothctl devices Connected 2>/dev/null
    echo '---'
    bluetoothctl devices Paired 2>/dev/null
    echo '---'
    bluetoothctl devices 2>/dev/null
    ;;
  *)
    exit 2
    ;;
esac
