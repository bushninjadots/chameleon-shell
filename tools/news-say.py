#!/usr/bin/env python3
# Chameleon · tools/news-say.py — reads lines aloud with the voices of the radio, on this computer (services/NewsService.qml).
# stdin: {"voice": "am_puck", "speed": 1.05, "volume": 0.7, "lines": ["…"]}
# stdout: "NOW <n> <seconds>" as each line starts. Exit: 0 all said, 1 failed (stderr says why), 3 the voices are not here.
# It starts itself again with the Python of the voices (integrations/radio/station.sh voices). The model is in memory only while it speaks.
import json, os, queue, signal, subprocess, sys, tempfile, threading, wave

APP = os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share"), "systemma-fm")
PY, MODEL, VOICES = (os.path.join(APP, *p) for p in (("venv", "bin", "python"), ("models", "kokoro-v1.0.onnx"), ("models", "voices-v1.0.bin")))
player = None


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
    os.nice(10)
    import numpy as np, onnxruntime as ort
    from kokoro_onnx import Kokoro
    o = ort.SessionOptions()
    o.intra_op_num_threads = max(1, min(4, (os.cpu_count() or 2) // 2))
    o.add_session_config_entry("session.intra_op.allow_spinning", "0")
    k = Kokoro.from_session(ort.InferenceSession(MODEL, o, providers=["CPUExecutionProvider"]), VOICES)
    ready = queue.Queue(2)

    def speak(folder):          # the next line is made while this one plays
        try:
            for n, line in enumerate(lines):
                x, sr = k.create(line, voice=voice, speed=speed, lang="en-gb" if voice[0] == "b" else "en-us")
                x = np.concatenate([x / max(1e-4, float(np.abs(x).max(initial=0))) * 0.9, np.zeros(int(sr * 0.35), dtype="float32")])
                f = os.path.join(folder, "%d.wav" % n)
                with wave.open(f, "wb") as w:
                    w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
                    w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
                ready.put((n, f, len(x) / sr))
            ready.put(None)
        except Exception as e:
            ready.put(e)

    global player
    with tempfile.TemporaryDirectory(prefix="chameleon-news-", dir=os.environ.get("XDG_RUNTIME_DIR")) as folder:
        def gone(*_):
            for f in os.listdir(folder):
                os.unlink(os.path.join(folder, f))
            os.rmdir(folder)
            stop()
        signal.signal(signal.SIGTERM, gone)
        signal.signal(signal.SIGINT, gone)
        threading.Thread(target=speak, args=(folder,), daemon=True).start()
        while (got := ready.get()) is not None:
            if isinstance(got, Exception):
                raise got
            n, f, secs = got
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
