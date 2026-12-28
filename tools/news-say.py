#!/usr/bin/env python3
# Chameleon · tools/news-say.py — reads lines aloud with the voices of the radio, on this computer (services/NewsService.qml).
# stdin: {"voice": "am_puck", "speed": 1.05, "volume": 0.7, "lines": ["…"], "asked": true}   asked: somebody waits for it
# stdout: "NOW <n> <seconds>" as each line starts (the seconds are a guess: a line is spoken sentence by sentence, so the first is heard at once),
#   "SAY {…}" as each sentence starts: what the pop-up draws with (heard() and services/news/NewsWords.js). Exit: 0 all said, 1 failed (stderr says why), 3 the voices are not here.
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


def person(k, job):
    """Whose voice it is. The second half of a voice is how it moves (melody and rhythm), the first how it sounds: the manner of a livelier one can be lent to it."""
    own = k.get_voice_style(str(job.get("voice") or "am_puck")).copy()
    if job.get("blend"):
        own = own * (1 - float(job["blend"][1])) + k.get_voice_style(str(job["blend"][0])) * float(job["blend"][1])
    if job.get("manner"):
        share = float(job["manner"][1])
        own[..., 128:] = own[..., 128:] * (1 - share) + k.get_voice_style(str(job["manner"][0]))[..., 128:] * share
    return own.astype("float32")


def pace(bit, i, last):
    """Nobody says every sentence the same: (how fast, how loud, the silence after it in seconds). A short remark takes its time, a long one hurries."""
    words = len(bit.split())
    fast = 0.90 if words <= 3 else 0.95 if words <= 6 else 1.03 if words > 16 else 1.0
    if bit.endswith("?"):
        fast *= 0.97
    fast *= (1.0, 1.02, 0.985, 1.01)[(i + words) % 4]
    rest = 0.45 if last else 0.06 if bit[-1:] in ",;:-–" else (0.34 if words <= 3 or bit[-1:] in "?!" else 0.26 if words > 12 else 0.2)
    return fast, 0.9 if words <= 4 and i else 1.0, rest


def heard(x, sr, words):
    """What the pop-up needs of a sentence: how loud it is, 50 times a second, in 8 bands and altogether (a character each, "0" is silence, + 63 the
    loudest), and when each word starts. The voice does not tell when: the words share the time it sounds by their length, cut at the pauses."""
    import numpy as np
    hop, n = sr // 50, 1024
    padded = np.pad(np.asarray(x, dtype="float32"), (n // 2, n))
    frames = np.stack([padded[p:p + n] for p in range(0, len(x), hop)])
    power = np.abs(np.fft.rfft(frames * np.hanning(n), axis=1)) ** 2
    freq, edges = np.fft.rfftfreq(n, 1 / sr), np.geomspace(110, 6500, 9)
    b = np.stack([np.sqrt(power[:, (freq >= lo) & (freq < hi)].mean(axis=1)) for lo, hi in zip(edges, edges[1:])] + [np.sqrt((frames ** 2).mean(axis=1))], axis=1)
    b = np.clip(b / np.maximum(1e-4, np.percentile(b, 97, axis=0)), 0, 1) ** 0.75
    on = np.flatnonzero(b[:, 8] > 0.1)
    if not len(on) or not words:
        return "", [], round(len(x) / sr, 2)
    first, last = on[0] / 50, (on[-1] + 1) / 50
    gaps = sorted(((a + 1) / 50, (c - a - 1) / 50) for a, c in zip(on, on[1:]) if c - a > 7)      # silent for 0.16 s and more: (start, length)
    ends = [i for i, w in enumerate(words[:-1]) if re.search(r"[,;:.!?…–]$", w)]
    gaps = sorted(sorted(gaps, key=lambda g: -g[1])[:len(ends)])
    ends = ends if len(gaps) == len(ends) else []      # no pause where the comma is: one even run
    size = [9 if w[:1].isdigit() else len(w) + 1.5 for w in words]
    at, start, a = [], first, 0
    for k, e in enumerate(ends + [len(words) - 1]):
        stop_ = gaps[k][0] if k < len(ends) else last
        whole, t = sum(size[a:e + 1]), start
        for i in range(a, e + 1):
            at.append(round(t, 2))
            t += max(0.0, stop_ - start) * size[i] / whole
        a, start = e + 1, sum(gaps[k]) if k < len(ends) else last
    return "".join(chr(48 + int(v)) for v in np.round(b * 63).ravel()), [[t, w] for t, w in zip(at, words)], round(len(x) / sr, 2)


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
            own = person(k, job)
            for n, line in enumerate(lines):
                bits, gain, before, whole = pieces(line), None, 0, len(line.split())
                for i, bit in enumerate(bits):
                    fast, loud, rest = pace(bit, i, i == len(bits) - 1)
                    x, sr = k.create(bit, voice=own, speed=speed * fast, lang="en-gb" if voice[0] == "b" else "en-us")
                    top = max(1e-4, float(np.abs(x).max(initial=0)))
                    gain = min(gain or 9e9, 0.9 / top)          # one loudness for the whole line
                    x = np.concatenate([x * gain * loud, np.zeros(int(sr * rest), dtype="float32")])
                    f = os.path.join(folder, "%d-%d.wav" % (n, i))
                    with wave.open(f, "wb") as w:
                        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
                        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
                    b, words, secs = heard(x, sr, bit.split())
                    said = {"n": n, "i": i, "secs": secs, "b": b, "w": words, "from": round(before / whole, 3), "to": round((before + len(bit.split())) / whole, 3)}
                    before += len(bit.split())
                    ready.put((n, i, f, whole / 3.2 / speed + 0.5, said))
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
            n, i, f, secs, said = got
            if i == 0:
                print("NOW %d %.1f" % (n, secs), flush=True)
            player = subprocess.Popen(["pw-play", "--volume", "%.2f" % volume, f], stderr=subprocess.PIPE)
            print("SAY " + json.dumps(said, separators=(",", ":")), flush=True)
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
