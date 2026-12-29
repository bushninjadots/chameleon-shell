#!/usr/bin/env python3
"""privacy-watch.py — who is using the microphone, a camera or the screen right now (services/PrivacyWatch.qml runs it).

Writes $XDG_RUNTIME_DIR/hypr-privacy.json {mic: [apps], cam: [apps], screen: [apps], since: {kind: time}} on every change, and
prints a line each time, so the shell knows when to read it.
- PipeWire: `pw-link --monitor` says when a stream starts or stops, and only then `pw-dump` is read. Nothing is polled. A stream
  that listens to a speaker's monitor (the bar's music bars) is not a microphone.
- Cameras that a program opens without PipeWire, as most browsers do: every 4 s, whether one of your programs has /dev/video*
  open. Only on a computer that has one.
Two copies never write at once: a second waits for the first to end. Somebody's own ~/.config/hypr/scripts/privacy-watch.py,
which writes the same file, is left to it. Exit: 0 left to their own, 3 pw-link or pw-dump is missing.
"""
import fcntl
import glob
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import threading
import time

RUN = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
OUT = os.path.join(RUN, "hypr-privacy.json")
OWN = os.path.expanduser("~/.config/hypr/scripts/privacy-watch.py")
DEV = os.environ.get("CHAMELEON_DEV", "/dev")      # for tools/privacy-check.mjs
IGNORE = {"pipewire", "wireplumber", "pipewire-pulse", "xdg-desktop-por"}      # /proc's names stop at 15 letters


def clean(name):
    return re.sub(r"\s+", " ", str(name or "unknown")).strip()[:40]


def streams(dump):
    """(mic, cam, screen): sorted names of the programs, from pw-dump's objects."""
    objs = {o.get("id"): o for o in dump}

    def props(oid):
        return ((objs.get(oid) or {}).get("info") or {}).get("props") or {}

    def app(p):
        c = props(p.get("client.id"))
        return clean(p.get("application.name") or p.get("application.process.binary") or c.get("application.name")
                     or c.get("application.process.binary") or p.get("node.name"))

    mic, cam, screen = set(), set(), set()
    for o in dump:
        if o.get("type") != "PipeWire:Interface:Link":
            continue
        info = o.get("info") or {}
        src, dst = props(info.get("output-node-id")), props(info.get("input-node-id"))
        kind, name, to = src.get("media.class") or "", src.get("node.name") or "", dst.get("media.class")
        if to == "Stream/Input/Audio" and re.match(r"Audio/(Source|Duplex)", kind) and str(dst.get("stream.capture.sink")).lower() != "true" \
                and not name.endswith(".monitor"):
            mic.add(app(dst))
        elif to == "Stream/Input/Video" and (name.startswith(("v4l2_", "libcamera_")) or src.get("device.api") in ("v4l2", "libcamera")):
            cam.add(app(dst))
        elif to == "Stream/Input/Video" and (kind.startswith("Video/Source") or kind == "Stream/Output/Video"):
            screen.add(app(dst))
    return sorted(mic), sorted(cam), sorted(screen)


def open_cameras(proc="/proc"):
    """Programs of this user that have a camera open themselves."""
    found = set()
    for pid in filter(str.isdigit, os.listdir(proc)):
        try:
            if os.stat(f"{proc}/{pid}").st_uid != os.getuid():
                continue
            if any(os.readlink(f.path).startswith(DEV + "/video") for f in os.scandir(f"{proc}/{pid}/fd")):
                with open(f"{proc}/{pid}/comm") as f:
                    name = f.read().strip()
                if name not in IGNORE:
                    found.add(clean(name))
        except OSError:
            continue
    return found


class Watch:
    def __init__(self):
        self.lock = threading.Lock()
        self.pipe = ([], [], [])
        self.direct = set()
        self.last = None
        self.since = {}

    def publish(self):
        with self.lock:
            mic, cam, screen = self.pipe
            new = {"mic": mic, "cam": sorted(set(cam) | self.direct), "screen": screen}
            if new == self.last:
                return
            for k in new:
                if not new[k]:
                    self.since.pop(k, None)
                else:
                    self.since.setdefault(k, int(time.time()))
            self.last = new
            with open(OUT + ".tmp", "w") as f:
                json.dump({**new, "since": self.since}, f)
            os.replace(OUT + ".tmp", OUT)
            print("changed", flush=True)

    def read(self):
        try:
            self.pipe = streams(json.loads(subprocess.run(["pw-dump", "--no-colors"], capture_output=True, text=True, timeout=8).stdout or "[]"))
        except (OSError, ValueError, subprocess.SubprocessError):
            return      # keep what was known
        self.publish()

    def cameras(self):
        while True:
            self.direct = open_cameras() if glob.glob(DEV + "/video*") else set()
            self.publish()
            time.sleep(4)

    def links(self):
        """One reading shortly after each burst of changes."""
        due = threading.Event()

        def reader():
            while True:
                due.wait()
                time.sleep(0.25)
                due.clear()
                self.read()
        threading.Thread(target=reader, daemon=True).start()
        while True:
            with subprocess.Popen(["setpriv", "--pdeathsig", "TERM", "--", "stdbuf", "-oL", "pw-link", "--links", "--monitor"],
                                  stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, errors="replace") as p:
                due.set()
                for _ in p.stdout:
                    due.set()
            self.pipe = ([], [], [])      # PipeWire is gone, and with it every stream
            self.publish()
            time.sleep(3)


def stop(*_):
    """Nobody watches any more, so nothing stale is shown. At once, without waiting for pw-link: that ends with this process."""
    if os.path.exists(OUT):
        os.unlink(OUT)
    os._exit(0)


def main():
    if os.path.exists(OWN):
        return 0
    if not shutil.which("pw-link") or not shutil.which("pw-dump"):
        print("[!] pw-link or pw-dump not found: install pipewire", file=sys.stderr)
        return 3
    guard = open(os.path.join(RUN, "chameleon-privacy.guard"), "w")
    fcntl.flock(guard, fcntl.LOCK_EX)
    signal.signal(signal.SIGTERM, stop)
    w = Watch()
    threading.Thread(target=w.cameras, daemon=True).start()
    w.links()


if __name__ == "__main__":
    sys.exit(main())
