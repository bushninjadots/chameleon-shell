#!/usr/bin/env python3
# Chameleon · tools/news-say.py — reads lines aloud with the voices of the radio, on this computer (services/NewsService.qml).
# stdin: {"voice": "am_puck", "speed": 1.05, "volume": 0.7, "lines": ["…"], "asked": true}   asked: somebody waits for it
# stdout: "NOW <n> <seconds>" as each line starts (the seconds are a guess: a line is spoken sentence by sentence, so the first is heard at once). Exit: 0 all said, 1 failed (stderr says why), 3 the voices are not here.
# It starts itself again with the Python of the voices (integrations/radio/station.sh voices). The model is in memory only while it speaks.
import json, os, queue, re, shutil, signal, subprocess, sys, tempfile, threading, wave

APP = os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share"), "systemma-fm")
PY, MODEL, VOICES = (os.path.join(APP, *p) for p in (("venv", "bin", "python"), ("models", "kokoro-v1.0.onnx"), ("models", "voices-v1.0.bin")))
player = None
SHORT = re.compile(r"(?:^|[\s(])(?:[A-Z]|[A-Z]\.[A-Z]|Mr|Mrs|Ms|Dr|St|No|vs|etc|approx|Inc|Ltd|Jr|Sr|Prof|Gen|Sen|Rep|Gov|[Vv]|e\.g|i\.e)\.$")


def pieces(line, most=170):
    """A line in sentences, so that the first is heard while the next is made. A long one is cut at a comma."""
    out = []
    for bit in re.split(r"(?<=[.!?…])\s+|(?<=[.!?…][\"”'’)])\s+", line.strip()):
        if out and (SHORT.search(out[-1]) or not re.match(r"[\W_]*[A-Z0-9]", bit) or (len(out) > 1 and len(bit) < 20 and len(out[-1]) < 90)):
            out[-1] += " " + bit
        elif bit:
            out.append(bit)
    cut = []
    for bit in out:
        while len(bit) > most and (at := max(bit.rfind(c, 40, most) for c in (", ", "; ", ": ", " - ", " – "))) > 0:
            cut.append(bit[:at + 1].strip())
            bit = bit[at + 1:].strip()
        cut.append(bit)
    return cut


def stop(*_):
    if player and player.poll() is None:
        player.kill()
    os._exit(143)


def main():
    if not all(os.path.exists(p) for p in (PY, MODEL, VOICES)):
        return 3
    if os.path.realpath(sys.prefix) != os.path.realpath(os.path.join(APP, "venv")):
        os.execv(PY, [PY, "-I", os.path.abspath(__file__)])
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    job = json.load(sys.stdin)
    lines = [str(l)[:900] for l in job["lines"]][:12]
    voice, speed, volume = str(job.get("voice") or "am_puck"), float(job.get("speed") or 1), max(0.05, min(1.0, float(job.get("volume") or 0.7)))
    if not job.get("asked"):
        os.nice(10)
    import numpy as np, onnxruntime as ort
    from kokoro_onnx import Kokoro
    o = ort.SessionOptions()
    o.intra_op_num_threads = max(1, min(4, (os.cpu_count() or 2) // 2))
    o.add_session_config_entry("session.intra_op.allow_spinning", "0")
    k = Kokoro.from_session(ort.InferenceSession(MODEL, o, providers=["CPUExecutionProvider"]), VOICES)
    ready = queue.Queue(4)

    def speak(folder):          # the next sentence is made while this one plays
        try:
            for n, line in enumerate(lines):
                bits, gain = pieces(line), None
                for i, bit in enumerate(bits):
                    x, sr = k.create(bit, voice=voice, speed=speed, lang="en-gb" if voice[0] == "b" else "en-us")
                    top = max(1e-4, float(np.abs(x).max(initial=0)))
                    gain = min(gain or 9e9, 0.9 / top)          # one loudness for the whole line
                    x = np.concatenate([x * gain, np.zeros(int(sr * (0.35 if i == len(bits) - 1 else 0.14)), dtype="float32")])
                    f = os.path.join(folder, "%d-%d.wav" % (n, i))
                    with wave.open(f, "wb") as w:
                        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
                        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
                    ready.put((n, i, f, len(line.split()) / 3.2 / speed + 0.5))
            ready.put(None)
        except Exception as e:
            ready.put(e)

    global player
    with tempfile.TemporaryDirectory(prefix="chameleon-news-", dir=os.environ.get("XDG_RUNTIME_DIR")) as folder:
        def gone(*_):
            shutil.rmtree(folder, ignore_errors=True)
            stop()
        signal.signal(signal.SIGTERM, gone)
        signal.signal(signal.SIGINT, gone)
        threading.Thread(target=speak, args=(folder,), daemon=True).start()
        while (got := ready.get()) is not None:
            if isinstance(got, Exception):
                raise got
            n, i, f, secs = got
            if i == 0:
                print("NOW %d %.1f" % (n, secs), flush=True)
            player = subprocess.Popen(["pw-play", "--volume", "%.2f" % volume, f], stderr=subprocess.PIPE)
            _, err = player.communicate()
            if player.returncode:
                raise RuntimeError(err.decode("utf-8", "replace").strip()[-200:] or "pw-play failed")
            os.unlink(f)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except FileNotFoundError as e:
        sys.exit("The sound could not be played: %s is missing." % (e.filename or "a program"))
    except Exception as e:
        sys.exit("The voice stopped: %s" % e)
