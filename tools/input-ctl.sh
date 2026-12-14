#!/usr/bin/env bash
# input-ctl — Hyprland keyboard/LED probe & xkb layout cycler (called by InputWatchService.qml).
set -euo pipefail

cmd="${1:-devices}"
case "$cmd" in
  devices)
    hyprctl devices -j 2>/dev/null || echo '{}'
    ;;
  cycle)
    kb="${2:-}"
    if [ -n "$kb" ]; then
      hyprctl switchxkblayout "$kb" next >/dev/null 2>&1 || hyprctl switchxkblayout all next >/dev/null 2>&1 || true
    else
      hyprctl switchxkblayout all next >/dev/null 2>&1 || true
    fi
    ;;
  leds)
    for d in /sys/class/leds/*kbd_backlight; do
      [ -d "$d" ] || continue
      val=$(cat "$d/brightness" 2>/dev/null || echo 0)
      max=$(cat "$d/max_brightness" 2>/dev/null || echo 1)
      printf "kbd\t%s\t%s\t%s\n" "$d" "$val" "$max"
      break
    done
    for d in /sys/class/leds/*::capslock; do
      [ -d "$d" ] || continue
      val=$(cat "$d/brightness" 2>/dev/null || echo 0)
      printf "caps\t%s\t%s\t1\n" "$d" "$val"
      break
    done
    for d in /sys/class/leds/*::numlock; do
      [ -d "$d" ] || continue
      val=$(cat "$d/brightness" 2>/dev/null || echo 0)
      printf "num\t%s\t%s\t1\n" "$d" "$val"
      break
    done
    ;;
  *)
    exit 1
    ;;
esac
