#!/usr/bin/env python3
"""window-cost.py — what the windows on screen and the computer use (modules/overview/room/RoomCost.qml, only while the overview is open).

window-cost.py [seconds]: reads lines of window process ids ("123 456") on stdin, the last line counts, and prints one
JSON line a round: {"windows": {"123": [share of one core, GiB], ...}, "gpu": 0..1 or -1 (no counter to read),
"net": bytes a second in and out, "disk": bytes a second read and written}. A window's cost is its process and everything that process
started, but not another window it started (a browser opened from a terminal counts for itself). Memory is the process's
own (anonymous and shared pages), without the program files every process shares. Ends when stdin closes.
"""
import glob
import json
import os
import select
import sys
import time

PROC, SYS = "/proc", "/sys"
TICK = os.sysconf("SC_CLK_TCK")


def table():
    """pid -> (parent, processor ticks so far, start time)"""
    out = {}
    for name in os.listdir(PROC):
        if not name.isdigit():
            continue
        try:
            with open(f"{PROC}/{name}/stat", encoding="utf8", errors="replace") as f:
                rest = f.read().rpartition(")")[2].split()     # the name in front may hold spaces and brackets
            out[int(name)] = (int(rest[1]), int(rest[11]) + int(rest[12]), int(rest[19]))
        except (OSError, ValueError, IndexError):
            continue                                           # it ended meanwhile
    return out


def memory(pid):
    kib = 0
    try:
        with open(f"{PROC}/{pid}/status", encoding="utf8", errors="replace") as f:
            for line in f:
                if line.startswith(("RssAnon:", "RssShmem:")):
                    kib += int(line.split()[1])
    except (OSError, ValueError, IndexError):
        pass
    return kib


def families(pids, now):
    """pid -> the processes that count for it"""
    children = {}
    for pid, row in now.items():
        children.setdefault(row[0], []).append(pid)
    out = {}
    for top in pids:
        todo, mine = [top] if top in now else [], set()
        while todo:
            pid = todo.pop()
            if pid in mine:
                continue
            mine.add(pid)
            todo += [c for c in children.get(pid, []) if c not in pids]
        out[top] = mine
    return out


def costs(pids, before, now, seconds):
    out = {}
    for top, mine in families(pids, now).items():
        # a process that is new, or has taken a freed number, starts counting with the next round
        ticks = sum(now[p][1] - before[p][1] for p in mine if p in before and before[p][2] == now[p][2])
        out[str(top)] = [round(max(0, ticks) / TICK / seconds, 2), round(sum(map(memory, mine)) / 1048576, 2)]
    return out


def graphics():
    """the busiest graphics card, 0..1, or -1 when none tells (AMD cards do)"""
    best = -1.0
    for f in glob.glob(f"{SYS}/class/drm/card*/device/gpu_busy_percent"):
        try:
            with open(f, encoding="utf8") as h:
                best = max(best, int(h.read()) / 100)
        except (OSError, ValueError):
            pass
    return best


def moved():
    """bytes so far through the real network cards, and to and from the real disks (not what lies on top of them)"""
    net = disk = 0
    try:
        with open(f"{PROC}/net/dev", encoding="utf8") as f:
            for line in f:
                name, colon, rest = line.partition(":")
                if colon and os.path.exists(f"{SYS}/class/net/{name.strip()}/device"):
                    n = rest.split()
                    net += int(n[0]) + int(n[8])
    except (OSError, ValueError, IndexError):
        pass
    try:
        with open(f"{PROC}/diskstats", encoding="utf8") as f:
            for line in f:
                n = line.split()
                if os.path.exists(f"{SYS}/block/{n[2]}/device"):
                    disk += (int(n[5]) + int(n[9])) * 512
    except (OSError, ValueError, IndexError):
        pass
    return net, disk


def main():
    every = max(0.5, float(sys.argv[1])) if len(sys.argv) > 1 else 2.0
    pids, before, bytes_, at, wait, rest = None, None, (0, 0), 0.0, 0.0, b""
    while True:
        if select.select([0], [], [], wait if pids is not None else None)[0]:
            chunk = os.read(0, 65536)
            if not chunk:
                return
            *lines, rest = (rest + chunk).split(b"\n")
            if lines:
                asked = {int(w) for w in lines[-1].split() if w.isdigit() and int(w) > 1}
                if asked != pids:
                    pids, wait = asked, 0.0 if before is None else max(0.0, min(0.4, wait))
            if before is not None:
                wait = max(0.0, wait)
            continue
        now, through, t = table(), moved(), time.monotonic()
        if before is not None and t - at >= 0.2:
            net, disk = (round(max(0, b - a) / (t - at)) for a, b in zip(bytes_, through))
            print(json.dumps({"windows": costs(pids, before, now, t - at), "gpu": graphics(), "net": net, "disk": disk}), flush=True)
            wait = every
        else:
            wait = 0.5                                         # the first answer comes soon
        before, bytes_, at = now, through, t


if __name__ == "__main__":
    try:
        main()
    except (BrokenPipeError, KeyboardInterrupt):
        sys.exit(0)
