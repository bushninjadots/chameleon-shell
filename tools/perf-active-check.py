#!/usr/bin/env python3
"""Chameleon · tools/perf-active-check.py — non-destructive telemetry for live quickshell CPU/wakeups/RSS,
battery power draw, and GPU busy % (no edits to live shell state).

  python3 -I tools/perf-active-check.py [--seconds 5]
"""
import glob, json, os, sys, time

TICK = os.sysconf("SC_CLK_TCK")


def arg(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def find_quickshell_pids():
    out = []
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        try:
            with open("/proc/%s/comm" % d) as f:
                comm = f.read().strip()
            if comm in ("quickshell", "qs"):
                out.append(int(d))
        except OSError:
            pass
    return sorted(out)


def tree(root_pid):
    kids = {}
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        try:
            with open("/proc/%s/stat" % d) as f:
                ppid = int(f.read().rsplit(")", 1)[1].split()[1])
            kids.setdefault(ppid, []).append(int(d))
        except (OSError, ValueError, IndexError):
            pass
    out, todo = [], [root_pid]
    while todo:
        p = todo.pop()
        out.append(p)
        todo.extend(kids.get(p, []))
    return out


def sample_pid(pid):
    ticks = switches = rss = 0
    for p in tree(pid):
        try:
            with open("/proc/%d/stat" % p) as f:
                fields = f.read().rsplit(")", 1)[1].split()
            ticks += int(fields[11]) + int(fields[12])
            for t in os.listdir("/proc/%d/task" % p):
                with open("/proc/%d/task/%s/status" % (p, t)) as f:
                    for line in f:
                        if line.startswith(("voluntary_ctxt_switches", "nonvoluntary_ctxt_switches")):
                            switches += int(line.split()[1])
            with open("/proc/%d/status" % p) as f:
                for line in f:
                    if line.startswith("VmRSS:"):
                        rss += int(line.split()[1])
        except (OSError, ValueError, IndexError):
            pass
    return ticks, switches, rss


def read_battery():
    out = []
    for bat in sorted(glob.glob("/sys/class/power_supply/BAT*")):
        try:
            status = open(os.path.join(bat, "status")).read().strip()
            cap = int(open(os.path.join(bat, "capacity")).read().strip())
            watts = None
            p_path = os.path.join(bat, "power_now")
            if os.path.exists(p_path):
                watts = round(int(open(p_path).read().strip()) / 1e6, 2)
            out.append({"name": os.path.basename(bat), "status": status, "capacityPct": cap, "powerW": watts})
        except (OSError, ValueError):
            pass
    return out


def read_gpu_busy():
    vals = []
    for path in sorted(glob.glob("/sys/class/drm/card*/device/gpu_busy_percent")):
        try:
            vals.append({"card": path.split("/")[4], "busyPct": int(open(path).read().strip())})
        except (OSError, ValueError):
            pass
    return vals


def main():
    seconds = max(1.0, float(arg("--seconds", "5")))
    pids = find_quickshell_pids()
    if not pids:
        print(json.dumps({"ok": False, "error": "no running quickshell process", "battery": read_battery(), "gpu": read_gpu_busy()}))
        return 0

    t0 = time.monotonic()
    s0 = {p: sample_pid(p) for p in pids}
    gpu_samples = []
    steps = max(1, int(seconds))
    for _ in range(steps):
        time.sleep(seconds / steps)
        g = read_gpu_busy()
        if g:
            gpu_samples.append(g)
    dt = max(0.1, time.monotonic() - t0)
    s1 = {p: sample_pid(p) for p in pids}

    procs = []
    for p in pids:
        if not os.path.exists("/proc/%d" % p):
            continue
        a, b = s0[p], s1[p]
        if b[2] <= 0:
            continue
        procs.append({
            "pid": p,
            "cpuPct": round(max(0.0, (b[0] - a[0]) / TICK / dt * 100), 2),
            "wakeupsPerS": round(max(0.0, (b[1] - a[1]) / dt), 1),
            "rssMb": round(b[2] / 1024, 1)
        })

    gpu_avg = []
    if gpu_samples:
        cards = [c["card"] for c in gpu_samples[0]]
        for idx, card in enumerate(cards):
            avg = round(sum(row[idx]["busyPct"] for row in gpu_samples if idx < len(row)) / len(gpu_samples), 1)
            gpu_avg.append({"card": card, "avgBusyPct": avg})

    report = {"ok": True, "sampleSeconds": round(dt, 2), "processes": procs, "battery": read_battery(), "gpu": gpu_avg}
    for pr in procs:
        print("PID %-7d %6.2f%% CPU  %6.1f wakeups/s  %6.1f MB RSS" % (pr["pid"], pr["cpuPct"], pr["wakeupsPerS"], pr["rssMb"]), file=sys.stderr)
    print(json.dumps(report))
    return 0


if __name__ == "__main__":
    sys.exit(main())
