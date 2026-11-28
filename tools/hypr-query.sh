#!/usr/bin/env bash
set -u
case "${1:-state}" in
  state)
    hyprctl getoption decoration:blur:enabled -j 2>/dev/null || echo '{}'
    echo '---'
    hyprctl getoption general:layout -j 2>/dev/null || echo '{}'
    echo '---'
    hyprctl getoption scrolling:column_width -j 2>/dev/null || echo '{}'
    echo '---'
    hyprctl getoption scrolling:direction -j 2>/dev/null || echo '{}'
    echo '---'
    hyprctl getoption decoration:dim_inactive -j 2>/dev/null || echo '{}'
    echo '---'
    hyprctl getoption animations:enabled -j 2>/dev/null || echo '{}'
    ;;
  geometry)
    hyprctl getoption general:gaps_out -j 2>/dev/null || echo '{}'
    echo '---'
    hyprctl getoption general:gaps_in -j 2>/dev/null || echo '{}'
    echo '---'
    hyprctl getoption decoration:rounding -j 2>/dev/null || echo '{}'
    echo '---'
    hyprctl getoption general:border_size -j 2>/dev/null || echo '{}'
    echo '---'
    hyprctl getoption decoration:rounding_power -j 2>/dev/null || echo '{}'
    ;;
  windows)
    hyprctl activeworkspace -j 2>/dev/null || echo '{}'
    echo '---'
    hyprctl activewindow -j 2>/dev/null || echo '{}'
    echo '---'
    hyprctl clients -j 2>/dev/null || echo '[]'
    ;;
  *)
    exit 2
    ;;
esac
