#!/usr/bin/env python3
"""Chameleon · tools/deck-log.py ID NAME MODE COMMAND [ARG…] — run a Command Deck row as if typed in fish, and note how it
went for the deck's History: when, how long, the exit code and the last lines it printed. The output still goes where it
would have gone. In a terminal it runs inside script(1), so colours, prompts and passwords work as always; without script,
or for MODE tui, only the exit code is noted. Passwords are not shown on the screen, so they are not noted either.
The list is ~/.local/state/chameleon/deck-runs.json, for you alone to read, the newest 40."""
import fcntl
import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import sys
import tempfile
import time

STATE = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "chameleon", "deck-runs.json")
KEEP, LINES, WIDTH = 40, 12, 200


def tail(raw):
    text = raw.decode("utf-8", "replace")
    text = re.sub(r"\x1b\][^\x07\x1b]*(\x07|\x1b\\)|\x1b[\[(][0-9;?<>=!]*[ -/]*[@-~]|\x1b.", "", text)
    rows = [re.sub(r"[\x00-\x08\x0b-\x1f\x7f]", "", line.rstrip("\r").rpartition("\r")[2]).rstrip() for line in text.split("\n")]
    return [r[:WIDTH] for r in rows if r.strip()][-LINES:]


def note(row):
    os.makedirs(os.path.dirname(STATE), exist_ok=True)
    with open(STATE + ".lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        try:
            with open(STATE) as fh:
                rows = json.load(fh)["runs"]
            assert isinstance(rows, list)
        except (OSError, ValueError, KeyError, TypeError, AssertionError):
            rows = []
        fd = os.open(STATE + ".tmp", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w") as fh:
            json.dump({"runs": ([row] + rows)[:KEEP]}, fh)
        os.replace(STATE + ".tmp", STATE)


def in_terminal(cmd):
    with tempfile.NamedTemporaryFile(prefix="chameleon-deck-") as log:
        shell = os.environ.get("SHELL", "/bin/sh")
        # script starts $SHELL -c: make that a plain sh, and give the command your own shell back
        code = subprocess.run(["script", "-q", "-e", "-f", "-c", "SHELL=%s exec %s" % (shlex.quote(shell), shlex.join(cmd)), log.name],
                              env={**os.environ, "SHELL": "/bin/sh"}).returncode
        size = os.path.getsize(log.name)
        log.seek(max(0, size - 65536))
        raw = log.read()
    raw = re.sub(rb"^Script started on [^\n]*\n", b"", raw)
    return code, tail(re.sub(rb"\n?Script done on [^\n]*\n?$", b"", raw))


def passed_on(cmd):
    child = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)

    def stop(*_):
        try:
            os.killpg(child.pid, signal.SIGTERM)
        except OSError:
            pass
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    kept = b""
    while True:
        part = os.read(child.stdout.fileno(), 65536)
        if not part:
            break
        kept = (kept + part)[-65536:]
        try:
            os.write(1, part)
        except OSError:
            pass
    return child.wait(), tail(kept)


def main():
    if len(sys.argv) < 5:
        sys.exit(__doc__)
    ident, name, mode, command, *args = sys.argv[1:]
    cmd = ["fish", "-c", command, "--", *args]
    began = time.time()
    try:
        if mode == "tui" or os.isatty(1) and not shutil.which("script"):
            code, out = subprocess.run(cmd).returncode, []
        elif os.isatty(1):
            code, out = in_terminal(cmd)
        else:
            code, out = passed_on(cmd)
    except KeyboardInterrupt:
        code, out = 130, []
    except OSError as error:
        code, out = 127, [str(error)]
        print("[!] %s" % error, file=sys.stderr)
    code = 128 - code if code < 0 else code
    try:
        note({"id": ident, "name": name, "mode": mode, "command": command, "args": args, "at": int(began), "took": round(time.time() - began, 1), "code": code, "out": out})
    except OSError:
        pass
    sys.exit(code)


if __name__ == "__main__":
    main()
