#!/usr/bin/env python3
"""song-loudness.py — how loud a song is, part by part, for the full-screen music player's pictures.

Usage: python3 -I tools/song-loudness.py mpd <uri> | file <path or file:// address>
Prints one JSON line: {"levels": [240 numbers, 0..1]} or {"error": "..."} (exit 1). `mpd` looks the song up in MPD's own
music folder. ffmpeg reads the file (4 kHz, one channel); nothing is played and nothing leaves the machine. Answers are
kept under ~/.cache/chameleon/loudness, by path, size and date, the newest 3000 of them.
"""
import array, hashlib, json, os, subprocess, sys, tempfile, urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "chameleon", "loudness")
PARTS, RATE, KEEP = 240, 4000, 3000
LONGEST = 3 * 3600 * RATE * 2          # bytes: three hours; a longer one is cut there and not used


def find(kind, name):
    """The file on disk, or ""."""
    if kind == "file":
        path = urllib.parse.unquote(name[7:]) if name.startswith("file://") else name
        return path if os.path.isabs(path) and os.path.isfile(path) else ""
    if "://" in name:
        return ""
    sys.path.insert(0, HERE)
    import mpd
    if os.path.isabs(name):
        return name if os.path.isfile(name) else ""
    for root in mpd.music_roots(mpd.Mpd()):
        path = os.path.realpath(os.path.join(root, name))
        if path.startswith(os.path.realpath(root) + os.sep) and os.path.isfile(path):
            return path
    return ""


def levels(samples, parts=PARTS):
    """The loudness of each part: its root mean square, spread so that a quiet part is low and the loudest is 1."""
    n = len(samples)
    if n < parts:
        return None
    out = []
    for i in range(parts):
        cut = samples[n * i // parts:n * (i + 1) // parts]
        step = max(1, len(cut) // 2000)
        cut = cut[::step]
        out.append((sum(v * v for v in cut) / len(cut)) ** 0.5)
    ranked = sorted(out)
    low, high = ranked[parts // 20], ranked[-parts // 50]
    if high < 1:
        return [0.0] * parts           # silence
    low = min(low, high * 0.6)         # an even song stays high, it does not become all noise
    return [round(max(0.03, min(1.0, 0.12 + 0.88 * (v - low) / (high - low))), 3) if v > high * 0.02 else 0.0 for v in out]


def read(path):
    p = subprocess.Popen(["ffmpeg", "-nostdin", "-v", "error", "-threads", "1", "-i", "file:" + path, "-map", "0:a:0", "-ac", "1", "-ar", str(RATE), "-f", "s16le", "-"],
                         stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    try:
        data = p.stdout.read(LONGEST + 1)
        if len(data) > LONGEST:
            return None
        if p.wait(timeout=10) != 0:
            return None                # broken half way: its parts would lie in the wrong places
    finally:
        if p.poll() is None:
            p.kill()
            p.wait()
    samples = array.array("h")
    samples.frombytes(data[:len(data) // 2 * 2])
    if sys.byteorder == "big":
        samples.byteswap()
    return levels(samples)


def prune():
    try:
        files = [e for e in os.scandir(CACHE) if e.name.endswith(".json")]
        if len(files) > KEEP:
            for e in sorted(files, key=lambda e: e.stat().st_mtime)[:len(files) - KEEP]:
                os.unlink(e.path)
    except OSError:
        pass


def run(kind, name):
    path = find(kind, name)
    if not path:
        return {"error": "no such file"}
    st = os.stat(path)
    kept = os.path.join(CACHE, hashlib.sha1(("%s\n%d\n%d" % (path, st.st_size, st.st_mtime_ns)).encode("utf-8", "surrogateescape")).hexdigest()[:24] + ".json")
    try:
        with open(kept, encoding="utf-8") as fh:
            got = json.load(fh)
        if isinstance(got.get("levels"), list) and len(got["levels"]) == PARTS:
            return got
    except (OSError, ValueError, AttributeError):
        pass
    os.nice(10)
    found = read(path)
    if not found:
        return {"error": "can't be read"}
    got = {"levels": found}
    try:
        os.makedirs(CACHE, exist_ok=True)
        fd, tmp = tempfile.mkstemp(dir=CACHE)
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(got, fh)
        os.replace(tmp, kept)
        prune()
    except OSError:
        pass                           # it is only not kept
    return got


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("mpd", "file"):
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    try:
        answer = run(sys.argv[1], sys.argv[2])
    except (OSError, LookupError, ImportError, subprocess.SubprocessError) as e:
        answer = {"error": str(e)}
    print(json.dumps(answer))
    sys.exit(1 if "error" in answer else 0)
