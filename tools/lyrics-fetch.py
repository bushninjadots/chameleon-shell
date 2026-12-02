#!/usr/bin/env python3
"""lyrics-fetch.py — time-synced lyrics for one track from LRCLIB (https://lrclib.net, free, no key).

Usage: python3 -I lyrics-fetch.py <artist> <title> <album> <duration-seconds>
Prints one JSON line: {"synced": "<LRC text>", "plain": "<text>"} or {"none": true}.
Answers are cached in ~/.cache/chameleon/lyrics (misses too, for a day) so a track is asked for once.
Only the track's artist / title / album / length leave the machine. Exit 0 always unless the arguments are bad (2).
"""
import hashlib
import json
import os
import sys
import time
import urllib.parse
import urllib.request

API = "https://lrclib.net/api"
UA = "chameleon-shell (quickshell lyrics)"
MISS_TTL = 86400


def cache_path(key):
    base = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "chameleon", "lyrics")
    os.makedirs(base, exist_ok=True)
    return os.path.join(base, hashlib.sha1(key.encode("utf-8")).hexdigest() + ".json")


def get(path, params):
    url = API + path + "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    try:
        with urllib.request.urlopen(req, timeout=8) as r:
            return json.loads(r.read().decode("utf-8"))
    except Exception:
        return None


def pick(rec):
    if not isinstance(rec, dict) or rec.get("instrumental"):
        return None
    synced, plain = rec.get("syncedLyrics") or "", rec.get("plainLyrics") or ""
    return {"synced": synced, "plain": plain} if (synced or plain) else None


def main():
    if len(sys.argv) != 5:
        print("usage: lyrics-fetch.py <artist> <title> <album> <duration>", file=sys.stderr)
        return 2
    artist, title, album, dur = (a.strip() for a in sys.argv[1:])
    if not title:
        print(json.dumps({"none": True}))
        return 0
    try:
        seconds = int(round(float(dur)))
    except ValueError:
        seconds = 0
    path = cache_path("\n".join([artist.lower(), title.lower(), album.lower(), str(seconds)]))
    try:
        with open(path, encoding="utf-8") as f:
            cached = json.load(f)
        if not cached.get("none") or time.time() - os.path.getmtime(path) < MISS_TTL:
            print(json.dumps(cached))
            return 0
    except (OSError, ValueError):
        pass

    params = {"artist_name": artist, "track_name": title}
    if album:
        params["album_name"] = album
    if seconds > 0:
        params["duration"] = seconds
    found = pick(get("/get", params))
    if not found:
        hits = get("/search", {"artist_name": artist, "track_name": title}) or []
        hits = [h for h in hits if isinstance(h, dict)]
        if seconds > 0:
            hits.sort(key=lambda h: abs(float(h.get("duration") or 0) - seconds))
        hits.sort(key=lambda h: not h.get("syncedLyrics"))
        for h in hits[:5]:
            found = pick(h)
            if found:
                break
    out = found or {"none": True}
    try:
        tmp = path + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump(out, f)
        os.replace(tmp, path)
    except OSError:
        pass
    print(json.dumps(out))
    return 0


if __name__ == "__main__":
    sys.exit(main())
