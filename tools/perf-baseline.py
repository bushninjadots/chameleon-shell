#!/usr/bin/env python3
"""Chameleon · tools/perf-baseline.py — measure each look's idle cost and write presets/cost/looks.json.

Runs a COPY of the shell (rsync of this repo into $XDG_RUNTIME_DIR/chameleon-perf, its own HOME) next to the live one,
so the live shell, state/*.json and ~/.config/hypr are never touched. For each preset: presetKeep, settle, then sample
the copy's process tree once a second: CPU % of one core, wakeups/s (context switches), RSS.

  python3 -I tools/perf-baseline.py [--presets a,b] [--settle 15] [--seconds 30] [--gate]

Writes presets/cost/looks.json (generated; the SYS.CFG Looks card shows it).
--gate exits 1 when a look is over the limits (default 1.5 % CPU, 400 wakeups/s) or 50 % worse than the previous run.
Output: a markdown table on stderr, one JSON line on stdout. Exit 3 when qs or rsync is missing.
"""
import json, os, shutil, signal, subprocess, sys, time
from datetime import datetime, timezone

ROOT = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
TICK = os.sysconf("SC_CLK_TCK")
LIMIT_CPU, LIMIT_WAKE, WORSE = 1.5, 400.0, 1.5


def arg(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def tree(pid):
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
    out, todo = [], [pid]
    while todo:
        p = todo.pop()
        out.append(p)
        todo.extend(kids.get(p, []))
    return out


def sample(pid):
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


def main():
    qs = shutil.which("qs") or shutil.which("quickshell")
    if not qs or not shutil.which("rsync"):
        print("[!] needs quickshell (qs) and rsync", file=sys.stderr)
        return 3
    presets = sorted(f[:-5] for f in os.listdir(os.path.join(ROOT, "presets")) if f.endswith(".json"))
    if "--presets" in sys.argv:
        presets = [p for p in arg("--presets", "").split(",") if p in presets]
    settle, seconds = float(arg("--settle", "15")), float(arg("--seconds", "30"))

    base = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "chameleon-perf")
    copy, home = os.path.join(base, "shell"), os.path.join(base, "home")
    shutil.rmtree(base, ignore_errors=True)
    os.makedirs(os.path.join(home, ".config", "hypr"))
    subprocess.run(["rsync", "-a", "--exclude", ".git", "--exclude", "docs", "--exclude", "design", "--exclude", "data",
                    "--exclude", "audit", "--exclude", "state/snapshots", ROOT + "/", copy + "/"], check=True)
    real = os.path.expanduser("~")
    lua = os.path.join(real, ".config", "hypr", "hyprland.lua")
    if os.path.exists(lua):
        shutil.copy(lua, os.path.join(home, ".config", "hypr"))
    for d in (".cache", "Pictures"):   # matugen colours and wallpapers, read-only use
        if os.path.exists(os.path.join(real, d)):
            os.symlink(os.path.join(real, d), os.path.join(home, d))
    env = dict(os.environ, HOME=home)

    load = float(open("/proc/loadavg").read().split()[0])
    t0 = time.monotonic()
    proc = subprocess.Popen([qs, "-p", copy], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    ipc = lambda *a: subprocess.run([qs, "ipc", "-p", copy, "call"] + list(a), env=env, capture_output=True, text=True, timeout=10).stdout.strip()
    startup = None
    for _ in range(120):
        if subprocess.run([qs, "ipc", "-p", copy, "show"], env=env, capture_output=True).returncode == 0:
            startup = round(time.monotonic() - t0, 2)
            break
        time.sleep(0.25)
    results = {}
    try:
        if startup is None:
            print("[!] the shell copy did not answer IPC", file=sys.stderr)
            return 2
        # startup work (wallpaper index + thumbnails) is not idle cost: wait for those helpers to finish (max 180 s)
        for _ in range(180):
            busy = False
            for p in tree(proc.pid)[1:]:
                try:
                    busy = busy or "wall-" in open("/proc/%d/cmdline" % p).read()
                except OSError:
                    pass
            if not busy:
                break
            time.sleep(1)
        for name in presets:
            if ipc("chameleon", "presetKeep", name) != "OK":
                print("[!] could not apply " + name, file=sys.stderr)
                continue
            time.sleep(settle)
            a, t1 = sample(proc.pid), time.monotonic()
            time.sleep(seconds)
            b, t2 = sample(proc.pid), time.monotonic()
            dt = t2 - t1
            busy = []
            for p in tree(proc.pid)[1:]:
                try:
                    cmd = open("/proc/%d/cmdline" % p).read()
                except OSError:
                    continue
                if "cava" in cmd and "audio" not in busy:
                    busy.append("audio")   # music is playing: the visualiser animates, so this is not idle cost
                if "wall-" in cmd and "wallpaper-index" not in busy:
                    busy.append("wallpaper-index")
            cpu = round((b[0] - a[0]) / TICK / dt * 100, 2)
            wake = round((b[1] - a[1]) / dt)
            results[name] = {"cpuPct": cpu, "wakeups": wake, "rssMb": round(b[2] / 1024),
                             "tier": "light" if cpu < 1.0 and wake < 250 else "heavy", "notIdle": busy}
            if busy:
                print("[!] %s measured while busy (%s): not an idle number" % (name, ", ".join(busy)), file=sys.stderr)
            print("%-18s %6.2f %% CPU  %5d wakeups/s  %4d MB" % (name, cpu, wake, round(b[2] / 1024)), file=sys.stderr)
    finally:
        os.killpg(proc.pid, signal.SIGTERM)
        try:
            proc.wait(5)
        except subprocess.TimeoutExpired:
            os.killpg(proc.pid, signal.SIGKILL)
        shutil.rmtree(base, ignore_errors=True)

    os.makedirs(os.path.join(ROOT, "presets", "cost"), exist_ok=True)
    path = os.path.join(ROOT, "presets", "cost", "looks.json")
    try:
        previous = json.load(open(path))
    except (OSError, ValueError):
        previous = {}
    meta = {"generatedAt": datetime.now(timezone.utc).isoformat(timespec="seconds"), "startupS": startup,
            "method": "tools/perf-baseline.py: copy of the shell beside the live one, settle %ds, sample %ds" % (settle, seconds),
            "machine": os.uname().nodename, "loadAvgBefore": load}
    merged = {k: v for k, v in previous.items() if k != "_meta"}
    merged.update(results)
    with open(path + ".tmp", "w") as f:
        json.dump(dict({"_meta": meta}, **merged), f, indent=2)
        f.write("\n")
    os.replace(path + ".tmp", path)

    over = []
    if "--gate" in sys.argv:
        for k, v in results.items():
            p = previous.get(k) or {}
            if v["cpuPct"] > LIMIT_CPU or v["wakeups"] > LIMIT_WAKE:
                over.append(k + " over the limit")
            elif p and (v["cpuPct"] > max(0.2, p.get("cpuPct", 0) * WORSE) or v["wakeups"] > max(50, p.get("wakeups", 0) * WORSE)):
                over.append(k + " 50% worse than the previous run")
    print(json.dumps({"ok": not over, "startupS": startup, "looks": results, "over": over}))
    return 1 if over else 0


if __name__ == "__main__":
    sys.exit(main())
