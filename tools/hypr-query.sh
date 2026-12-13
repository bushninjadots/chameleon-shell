#!/usr/bin/env bash
set -u
# hyprctl -j output may lack a trailing newline: always emit \n---\n so QML can split on it
sep() { printf '\n---\n'; }
case "${1:-state}" in
  state)
    hyprctl getoption decoration:blur:enabled -j 2>/dev/null || echo '{}'
    sep
    hyprctl getoption general:layout -j 2>/dev/null || echo '{}'
    sep
    hyprctl getoption scrolling:column_width -j 2>/dev/null || echo '{}'
    sep
    hyprctl getoption scrolling:direction -j 2>/dev/null || echo '{}'
    sep
    hyprctl getoption decoration:dim_inactive -j 2>/dev/null || echo '{}'
    sep
    hyprctl getoption animations:enabled -j 2>/dev/null || echo '{}'
    ;;
  geometry)
    hyprctl getoption general:gaps_out -j 2>/dev/null || echo '{}'
    sep
    hyprctl getoption general:gaps_in -j 2>/dev/null || echo '{}'
    sep
    hyprctl getoption decoration:rounding -j 2>/dev/null || echo '{}'
    sep
    hyprctl getoption general:border_size -j 2>/dev/null || echo '{}'
    sep
    hyprctl getoption decoration:rounding_power -j 2>/dev/null || echo '{}'
    ;;
  windows)
    hyprctl activeworkspace -j 2>/dev/null || echo '{}'
    sep
    hyprctl activewindow -j 2>/dev/null || echo '{}'
    sep
    hyprctl clients -j 2>/dev/null || echo '[]'
    sep
    hyprctl monitors -j 2>/dev/null || echo '[]'
    ;;
  *)
    exit 2
    ;;
esac
