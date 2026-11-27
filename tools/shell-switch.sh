#!/usr/bin/env bash
# Chameleon Shell · tools/shell-switch.sh — switch cleanly between Chameleon and geo-lidar's geo-odradek.
#   shell-switch.sh chameleon     stop geo-odradek (scene + daemon), start chameleon.service
#   shell-switch.sh geo-odradek   stop chameleon.service (halo gets its bar back), run geo-odradek-activate.sh
#   shell-switch.sh status        which one is running
# Same pattern as geo-lidar/tools/geo-odradek-activate.sh: kill by exact command line, nothing orphaned.
set -euo pipefail
GEO="${GEO_LIDAR:-$HOME/Projects/geo-lidar}"
SCENE_RE='^pleamar --scene .*/shells/geo-odradek/scene.plm'
DAEMON_RE="^python3 $GEO/daemon/geo_daemon.py\$"

geo_running() { pgrep -f "$SCENE_RE" >/dev/null; }
cham_running() { systemctl --user is-active --quiet chameleon.service; }

case "${1:-status}" in
  chameleon)
    pkill -f "$SCENE_RE" 2>/dev/null || true
    pkill -f "$DAEMON_RE" 2>/dev/null || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do geo_running || break; sleep 0.2; done
    systemctl --user start chameleon.service
    echo "chameleon: $(systemctl --user is-active chameleon.service)"
    ;;
  geo-odradek|geo)
    systemctl --user stop chameleon.service || true
    [ -x "$GEO/tools/geo-odradek-activate.sh" ] || { echo "not found: $GEO/tools/geo-odradek-activate.sh" >&2; exit 1; }
    "$GEO/tools/geo-odradek-activate.sh"
    echo "geo-odradek: $(geo_running && echo running || echo starting)"
    ;;
  status)
    echo "chameleon:   $(cham_running && echo running || echo stopped)"
    echo "geo-odradek: $(geo_running && echo running || echo stopped)"
    echo "geo daemon:  $(pgrep -f "$DAEMON_RE" >/dev/null && echo running || echo stopped)"
    ;;
  *) echo "usage: $0 chameleon|geo-odradek|status" >&2; exit 2 ;;
esac
