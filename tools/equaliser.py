#!/usr/bin/env python3
"""equaliser.py — the equaliser (services/EqualiserService.qml) as a PipeWire filter in front of the speakers.

Runs PipeWire's own filter-chain in a process of its own while the equaliser is on. WirePlumber (0.5 or newer) puts it
between every app and the output in use ("smart filter"), so the output, its volume and its keys stay as they are.
stdin: one JSON list a line, ["name:Control", number, ...]; the first one starts the filter, the others change it live.
stdout: "on" once the filter runs. Ends with stdin. Exit: 0 asked to stop, 1 PipeWire ended or refused, 3 something is missing.
"""
import json
import math
import os
import re
import select
import shutil
import signal
import subprocess
import sys
import tempfile
import time

NAME = "chameleon_eq"
# the chain, in order: one cut and one shelf at each end, eight hills between them (services/media/EqMath.js knows it too)
CHAIN = [("cut", "bq_highpass"), ("low", "bq_lowshelf")] + [("hill%d" % i, "bq_peaking") for i in range(8)] \
    + [("high", "bq_highshelf"), ("top", "bq_lowpass")]
OPEN = 200000.0      # where the last filter lets everything through; the others do that at 0
CONTROL = re.compile(r"^(?:(?:%s):(?:Freq|Q|Gain)|pre:Mult)$" % "|".join(n for n, _ in CHAIN))


def read_line(text):
    """The controls of one line as {name: number}, or None when it is not one."""
    try:
        flat = json.loads(text)
    except ValueError:
        return None
    if not isinstance(flat, list) or len(flat) % 2:
        return None
    out = {}
    for name, value in zip(flat[::2], flat[1::2]):
        if not isinstance(name, str) or not CONTROL.match(name) or isinstance(value, bool) \
                or not isinstance(value, (int, float)) or not math.isfinite(value):
            return None
        out[name] = float(value)
    return out


def config(controls):
    def node(name, label, keys):
        control = " ".join('"%s" = %.6f' % (k, controls.get("%s:%s" % (name, k), d)) for k, d in keys)
        return "{ type = builtin name = %s label = %s control = { %s } }" % (name, label, control)
    names = ["pre"] + [n for n, _ in CHAIN]
    nodes = [node("pre", "linear", [("Mult", 1.0)])]
    nodes += [node(n, label, [("Freq", OPEN if n == "top" else 0.0), ("Q", 0.7), ("Gain", 0.0)]) for n, label in CHAIN]
    links = ['{ output = "%s:Out" input = "%s:In" }' % pair for pair in zip(names, names[1:])]
    return """context.properties = { log.level = 0 }
context.spa-libs = { audio.convert.* = audioconvert/libspa-audioconvert support.* = support/libspa-support }
context.modules = [
  { name = libpipewire-module-rt args = { nice.level = -11 } flags = [ ifexists nofail ] }
  { name = libpipewire-module-protocol-native }
  { name = libpipewire-module-client-node }
  { name = libpipewire-module-adapter }
  { name = libpipewire-module-filter-chain args = {
      node.description = "Chameleon equaliser"
      media.name = "Chameleon equaliser"
      filter.graph = { nodes = [ %s ] links = [ %s ] }
      audio.channels = 2
      audio.position = [ FL FR ]
      capture.props = { node.name = "%s" media.class = Audio/Sink filter.smart = true filter.smart.name = "%s" }
      playback.props = { node.name = "%s_out" node.passive = true stream.dont-remix = true }
  } }
]
""" % ("\n".join(nodes), "\n".join(links), NAME, NAME, NAME)


def send(hand, controls):
    params = " ".join('"%s" %.6f' % pair for pair in controls.items())
    hand.stdin.write(("set-param %s Props { params = [ %s ] }\n" % (NAME, params)).encode())
    hand.stdin.flush()


def main():
    for program in ("pipewire", "pw-cli"):
        if not shutil.which(program):
            print("[!] %s not found, install the package pipewire" % program, file=sys.stderr)
            return 3
    first = read_line(sys.stdin.buffer.readline().decode("utf-8", "replace"))
    if first is None:
        print("[!] equaliser.py: the first line is no list of controls", file=sys.stderr)
        return 1
    here = os.path.dirname(os.path.abspath(__file__))
    tied = [os.path.join(here, "pdeath-exec.sh")]      # both end with this process, however it ends
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    folder = tempfile.mkdtemp(prefix="chameleon-eq-", dir=os.environ.get("XDG_RUNTIME_DIR") or None)
    path = os.path.join(folder, "filter.conf")
    chain = hand = None
    try:
        with open(path, "w", encoding="utf-8") as f:
            f.write(config(first))
        quiet = subprocess.DEVNULL
        chain = subprocess.Popen(tied + ["pipewire", "-c", path], stdin=quiet, stdout=quiet, stderr=quiet)
        time.sleep(0.3)
        if chain.poll() is not None:
            print("[!] PipeWire did not start the equaliser", file=sys.stderr)
            return 1
        hand = subprocess.Popen(tied + ["pw-cli"], stdin=subprocess.PIPE, stdout=quiet, stderr=quiet)
        time.sleep(0.2)                                # it has to meet PipeWire before it knows the filter by name
        print("on", flush=True)
        os.set_blocking(0, False)
        rest, state, told = b"", dict(first), True
        while True:
            ready, _, _ = select.select([0], [], [], 2 if told else 0.5)
            if chain.poll() is not None or hand.poll() is not None:
                print("[!] PipeWire ended", file=sys.stderr)
                return 1
            if not ready:
                if not told:                           # once more when the hand rests, so nothing is lost
                    told = True
                    send(hand, state)
                continue
            part = os.read(0, 65536)
            if not part:
                return 0
            lines = (rest + part).split(b"\n")
            rest = lines.pop()
            now = {}
            for line in lines:                         # a drag sends many: what came together is one change
                now.update(read_line(line.decode("utf-8", "replace")) or {})
            if now:
                state.update(now)
                told = False
                send(hand, now)
    except BrokenPipeError:
        return 1
    finally:
        for process in (hand, chain):
            if process and process.poll() is None:
                process.terminate()
        shutil.rmtree(folder, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
