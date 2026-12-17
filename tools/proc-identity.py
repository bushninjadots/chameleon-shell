#!/usr/bin/env python3
"""Snapshot process identities and signal only the original, same-user process."""
import os
import re
import signal
import subprocess
import sys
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


def list_processes():
    before = {}
    with os.scandir("/proc") as entries:
        for entry in entries:
            if entry.name.isdecimal():
                token = identity(entry.name)
                if token:
                    before[entry.name] = token
    result = subprocess.run(
        ["ps", "-ww", "-eo", "pid=,ppid=,pcpu=,pmem=,rss=,stat=,comm=,args=", "--sort=-pcpu"],
        check=True, capture_output=True, text=True, errors="replace",
        env={**os.environ, "LC_ALL": "C"},
    )
    for line in result.stdout.splitlines()[:150]:
        cols = line.split(None, 7)
        if len(cols) < 7 or not cols[0].isdecimal():
            continue
        if len(cols) == 7:
            cols.append(cols[6])
        pid = cols[0]
        token = before.get(pid, "")
        if not token or identity(pid) != token:
            token = "-"
        print("\t".join([s.replace("\t", " ") for s in cols] + [token]))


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
        elif len(sys.argv) == 5 and sys.argv[1] == "kill":
            send_signal(*sys.argv[2:])
        else:
            raise ValueError("Invalid process helper arguments")
    except (OSError, ValueError, subprocess.SubprocessError) as err:
        print(str(err), file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
