#!/usr/bin/env python3
"""player-position.py — where an MPRIS player is in its song, asked over D-Bus (services/media/PositionProbe.qml).

Usage: python3 -I tools/player-position.py <org.mpris.MediaPlayer2.name> <playing|paused>
Prints {"pos": seconds, "at": epoch ms of that reading}, or {"none": true} when the answer can't be trusted: some players
send a position that never moves. One that moves in whole steps is caught at the step. Exit 2 on bad arguments.
"""
import json
import re
import subprocess
import sys
import time

LIVE_GAP = 0.35        # seconds between two readings of a player that counts by itself
LIVE_SLACK = 0.12
STEP_WAIT = 1.3        # the longest wait for a player that counts in steps


def read(name):
    before = time.time()
    try:
        out = subprocess.run(["busctl", "--user", "--timeout=2", "get-property", name, "/org/mpris/MediaPlayer2",
                              "org.mpris.MediaPlayer2.Player", "Position"], capture_output=True, text=True, timeout=3).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    m = re.match(r"^[xtiun] (-?\d+)\s*$", out)
    return (int(m.group(1)) / 1e6, (before + time.time()) / 2) if m else None


def settle(first, take, pause=time.sleep):
    """The trusted reading (position, time) of a playing player, or None. `take` reads again, `pause` waits."""
    pause(LIVE_GAP)
    last = take()
    if not first or not last:
        return None
    if last[0] != first[0] and abs((last[0] - first[0]) - (last[1] - first[1])) <= LIVE_SLACK:
        return last
    end = first[1] + STEP_WAIT
    while last[1] < end:
        pause(0.04)
        new = take()
        if not new:
            return None
        if new[0] != last[0]:
            return new
        last = new
    return None


def main(argv):
    if len(argv) != 3 or not re.match(r"^org\.mpris\.MediaPlayer2\.[A-Za-z0-9_.-]+$", argv[1]) or argv[2] not in ("playing", "paused"):
        print("usage: player-position.py <org.mpris.MediaPlayer2.name> <playing|paused>", file=sys.stderr)
        return 2
    got = read(argv[1])
    if argv[2] == "playing":
        got = settle(got, lambda: read(argv[1]))
    print(json.dumps({"pos": got[0], "at": round(got[1] * 1000)} if got else {"none": True}))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
