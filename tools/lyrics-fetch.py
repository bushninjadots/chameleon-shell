#!/usr/bin/env python3
"""lyrics-fetch.py — time-synced lyrics for one track from LRCLIB (https://lrclib.net, free, no key).

Usage: python3 -I lyrics-fetch.py <artist> <title> <album> <duration-seconds>
Prints one JSON line with lyrics, an authoritative miss, or a retryable error.
Answers are cached in ~/.cache/chameleon/lyrics (misses too, for a day) so a track is asked for once.
Only the track's artist / title / album / length leave the machine. Exit 0 always unless the arguments are bad (2).
"""
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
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
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return None
        raise


def pick(rec):
    if not isinstance(rec, dict) or rec.get("instrumental"):
        return None
    synced, plain = rec.get("syncedLyrics") or "", rec.get("plainLyrics") or ""
    return {"synced": synced, "plain": plain} if (synced or plain) else None


NOISE = re.compile(r"\s*[\(\[][^\)\]]*(remaster|flac|mp3|explicit|bonus|deluxe|edition|version|live|mono|stereo|official|audio|video|hd|hq)[^\)\]]*[\)\]]", re.I)


def clean(s):
    """Tag noise LRCLIB doesn't index: "06. Monster", "Monster (Remastered 2011)", "Song - 2004 Remaster", "Album (FLAC)"."""
    s = re.sub(r"^\s*(?:\d{1,2}-\d{1,3}\s+|(?:\d{1,2}[-.]\s*)?\d{1,3}\s*[.\-_)]\s+)", "", s)     # leading track number
    s = NOISE.sub("", s)
    s = re.sub(r"\s+-\s+(?:\d{4}\s+)?(?:remaster(?:ed)?|live|mono|single version).*$", "", s, flags=re.I)
    return s.strip(" -_")


def lookup(artist, title, album, seconds):
    params = {"artist_name": artist, "track_name": title}
    if album:
        params["album_name"] = album
    if seconds > 0:
        params["duration"] = seconds
    found = pick(get("/get", params))
    if found:
        return found
    hits = get("/search", {"artist_name": artist, "track_name": title}) or []
    hits = [h for h in hits if isinstance(h, dict)]
    if seconds > 0:
        # a wildly different length is a different recording
        hits = [h for h in hits if not h.get("duration") or abs(float(h["duration"]) - seconds) < 20] or hits
        hits.sort(key=lambda h: abs(float(h.get("duration") or 0) - seconds))
    hits.sort(key=lambda h: not h.get("syncedLyrics"))
    for h in hits[:5]:
        found = pick(h)
        if found:
            return found
    return None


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

    try:
        found = lookup(artist, title, album, seconds)
        ct, ca = clean(title), clean(album)
        if not found and (ct, ca) != (title, album) and ct:
            found = lookup(artist, ct, ca, seconds)
        if not found and ct:
            first = re.split(r"\s*(?:,|;|&|\bfeat\.?|\bft\.?)\s*", artist, maxsplit=1, flags=re.I)[0]
            if first and first != artist:
                found = lookup(first, ct, "", seconds)
    except (OSError, ValueError, TypeError):
        print(json.dumps({"error": "Lyrics provider unavailable"}))
        return 0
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
