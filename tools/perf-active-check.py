#!/usr/bin/env python3
"""Chameleon · tools/perf-active-check.py — non-destructive telemetry for live quickshell CPU/wakeups/RSS,
battery power draw, and GPU busy % (no edits to live shell state).

  python3 -I tools/perf-active-check.py [--seconds 5] [--audit]

Exit: 0 measured, 1 --audit found errors in the journal, 77 nothing is running (so nothing was measured).
"""
import glob, json, os, re, subprocess, sys, time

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


def audit_pid(pid):
    rss = pss = priv = fds = threads = 0
    for p in tree(pid):
        try:
            with open("/proc/%d/smaps_rollup" % p) as f:
                for line in f:
                    if line.startswith("Rss:"):
                        rss += int(line.split()[1])
                    elif line.startswith("Pss:"):
                        pss += int(line.split()[1])
                    elif line.startswith("Private_Dirty:"):
                        priv += int(line.split()[1])
        except OSError:
            pass
        try:
            fds += len(os.listdir("/proc/%d/fd" % p))
        except OSError:
            pass
        try:
            threads += len(os.listdir("/proc/%d/task" % p))
        except OSError:
            pass
    return {"rssMb": round(rss / 1024, 1), "pssMb": round(pss / 1024, 1),
            "privateDirtyMb": round(priv / 1024, 1), "fds": fds, "threads": threads}


def scan_journal():
    try:
        res = subprocess.run(
            ["journalctl", "--user", "-u", "chameleon.service", "--since", "5 minutes ago", "--no-pager"],
            capture_output=True, text=True, timeout=5
        )
        if res.returncode != 0:
            return {"ok": False, "errorCount": 0, "lines": []}
        rx = re.compile(r"TypeError|ReferenceError|Binding loop|ERROR:|WARN.*@|is not a type")
        bad = [l for l in res.stdout.splitlines() if rx.search(l)]
        return {"ok": len(bad) == 0, "errorCount": len(bad), "lines": bad[-10:]}
    except (OSError, subprocess.SubprocessError):
        return {"ok": True, "errorCount": 0, "lines": []}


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
    audit = "--audit" in sys.argv
    pids = find_quickshell_pids()
    if not pids:
        print(json.dumps({"ok": False, "error": "no running quickshell process", "battery": read_battery(), "gpu": read_gpu_busy()}))
        print("SKIP the live shell's processor and memory use: no running Quickshell to measure")
        return 77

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
        dticks = max(0, b[0] - a[0])
        entry = {
            "pid": p,
            "ticks": dticks,
            "cpuPct": round(dticks / TICK / dt * 100, 2),
            "wakeupsPerS": round(max(0.0, (b[1] - a[1]) / dt), 1),
            "rssMb": round(b[2] / 1024, 1)
        }
        if audit:
            entry.update(audit_pid(p))
        procs.append(entry)

    gpu_avg = []
    if gpu_samples:
        cards = [c["card"] for c in gpu_samples[0]]
        for idx, card in enumerate(cards):
            avg = round(sum(row[idx]["busyPct"] for row in gpu_samples if idx < len(row)) / len(gpu_samples), 1)
            gpu_avg.append({"card": card, "avgBusyPct": avg})

    report = {"ok": True, "sampleSeconds": round(dt, 2), "processes": procs, "battery": read_battery(), "gpu": gpu_avg}
    if audit:
        j = scan_journal()
        report["journal"] = j
        if not j["ok"]:
            report["ok"] = False
    for pr in procs:
        extra = ("  %6.1f MB PSS  %6.1f MB PrivDirty  %d FDs  %d thr  %d ticks" % (
            pr.get("pssMb", 0), pr.get("privateDirtyMb", 0), pr.get("fds", 0), pr.get("threads", 0), pr.get("ticks", 0)
        )) if audit else ""
        print("PID %-7d %6.2f%% CPU  %6.1f wakeups/s  %6.1f MB RSS%s" % (pr["pid"], pr["cpuPct"], pr["wakeupsPerS"], pr["rssMb"], extra), file=sys.stderr)
    print(json.dumps(report))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
