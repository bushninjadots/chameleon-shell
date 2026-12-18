#!/usr/bin/env python3
"""Process table for the Task Manager (read straight from /proc) and signals to the original, same-user process only."""
import os
import re
import signal
import sys
import time
from pathlib import Path


def identity(pid):
    """Linux start ticks; reject processes not owned by the current user."""
    try:
        proc = Path("/proc") / str(pid)
        if proc.stat().st_uid != os.getuid():
            return ""
        stat = (proc / "stat").read_text()
        # comm can contain spaces and closing parentheses; field 22 is starttime.
        token = stat[stat.rfind(")") + 2:].split()[19]
        return token if token.isdecimal() else ""
    except (OSError, ValueError, IndexError):
        return ""


CLK = os.sysconf("SC_CLK_TCK")
PAGE_KB = os.sysconf("SC_PAGE_SIZE") // 1024
NCPU = os.cpu_count() or 1
INTERPRETERS = re.compile(r"^(python[0-9.]*|node|bash|sh|zsh|fish|perl|ruby|lua[0-9.]*|deno|bun)$")
SELF = str(os.getpid())


def mem_total_kb():
    try:
        with open("/proc/meminfo") as f:
            for line in f:
                if line.startswith("MemTotal:"):
                    return int(line.split()[1]) or 1
    except (OSError, ValueError, IndexError):
        pass
    return 1


def display_name(comm, argv):
    """A readable name: the script an interpreter runs, or argv[0] when comm was cut at 15 characters."""
    if INTERPRETERS.match(comm):
        for arg in argv[1:]:
            if arg == "-c" or arg == "-m":
                break
            if not arg.startswith("-"):
                return os.path.basename(arg) or comm
    base = os.path.basename(argv[0]) if argv else ""
    if len(comm) >= 15 and base.startswith(comm):
        return base
    return comm


def sample(cmd_cache):
    """One pass over /proc (no ps): {pid: (uid, comm, state, ppid, ticks, start, rss_kb, argv)}."""
    out = {}
    uid = os.getuid()
    with os.scandir("/proc") as entries:
        for entry in entries:
            pid = entry.name
            if not pid.isdecimal() or pid == SELF:
                continue
            try:
                owner = entry.stat().st_uid
                with open("/proc/" + pid + "/stat", "rb") as f:
                    stat = f.read().decode("utf-8", "replace")
                close = stat.rfind(")")
                comm = stat[stat.find("(") + 1:close].replace("\t", " ").replace("\n", " ")
                fields = stat[close + 2:].split()
                start = fields[19]
                key = (pid, start)
                argv = cmd_cache.get(key)
                if argv is None:
                    with open("/proc/" + pid + "/cmdline", "rb") as f:
                        raw = f.read()
                    argv = [a.decode("utf-8", "replace") for a in raw.split(b"\0") if a]
                    cmd_cache[key] = argv
                out[pid] = (owner == uid, comm, fields[0], fields[1], int(fields[11]) + int(fields[12]),
                            start, int(fields[21]) * PAGE_KB, argv)
            except (OSError, ValueError, IndexError):
                continue
    return out


def emit(prev, cur, dt, total_kb):
    """TSV rows: pid ppid cpu% mem% rss_kb state name args identity. cpu% is of the whole machine (all cores),
    measured over the last dt seconds, like the shell's CPU readout."""
    rows = []
    for pid, (mine, comm, state, ppid, ticks, start, rss_kb, argv) in cur.items():
        before = prev.get(pid)
        delta = ticks - before[4] if before and before[5] == start else 0
        cpu = max(0.0, delta / (CLK * dt * NCPU) * 100.0) if dt > 0 else 0.0
        args = " ".join(argv) if argv else "[" + comm + "]"
        rows.append([pid, ppid, "%.1f" % cpu, "%.1f" % (rss_kb * 100.0 / total_kb), str(rss_kb), state,
                     display_name(comm, argv), args, start if mine else "-"])
    lines = ["\t".join(c.replace("\t", " ").replace("\n", " ") for c in row) for row in rows]
    sys.stdout.write("\n".join(lines) + "\n.\n")
    sys.stdout.flush()


def list_processes():
    cache, total = {}, mem_total_kb()
    first = sample(cache)
    t = time.monotonic()
    time.sleep(0.25)
    emit(first, sample(cache), time.monotonic() - t, total)


def watch(interval_text):
    """Stream a frame every interval seconds (each ends with a "." line) until the reader goes away."""
    if not re.fullmatch(r"[0-9]{1,2}(\.[0-9]{1,2})?", interval_text):
        raise ValueError("Invalid interval")
    interval = min(30.0, max(0.5, float(interval_text)))
    cache, total = {}, mem_total_kb()
    prev, t = sample(cache), time.monotonic()
    time.sleep(0.3)                     # a quick first frame, then the steady rhythm
    while True:
        cur, now = sample(cache), time.monotonic()
        emit(prev, cur, now - t, total)
        prev, t = cur, now
        live = {(pid, v[5]) for pid, v in cur.items()}
        for key in [k for k in cache if k not in live]:
            del cache[key]
        if os.getppid() == 1:           # the shell went away
            return
        time.sleep(interval)


def send_signal(sig, pid_text, expected):
    if not re.fullmatch(r"[1-9][0-9]{0,9}", pid_text):
        raise ValueError("Refusing unsafe PID")
    pid = int(pid_text)
    if pid <= 1 or pid > 2147483647 or pid in (os.getpid(), os.getppid()):
        raise ValueError("Refusing unsafe PID")
    if sig not in ("TERM", "KILL"):
        raise ValueError("Unsupported signal")
    if not re.fullmatch(r"[0-9]+", expected):
        raise ValueError("Process identity missing; refresh the list")
    if not hasattr(os, "pidfd_open") or not hasattr(signal, "pidfd_send_signal"):
        raise ValueError("Safe process signaling is unavailable on this system")
    fd = os.pidfd_open(pid)
    try:
        if identity(pid) != expected:
            raise ValueError("Process exited, changed identity, or belongs to another user")
        signal.pidfd_send_signal(fd, getattr(signal, "SIG" + sig))
    finally:
        os.close(fd)


def main():
    try:
        if sys.argv[1:] == ["list"]:
            list_processes()
        elif len(sys.argv) == 3 and sys.argv[1] == "watch":
            watch(sys.argv[2])
        elif len(sys.argv) == 5 and sys.argv[1] == "kill":
            send_signal(*sys.argv[2:])
        else:
            raise ValueError("Invalid process helper arguments")
    except BrokenPipeError:
        return 0
    except (OSError, ValueError) as err:
        print(str(err), file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
