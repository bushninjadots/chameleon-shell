#!/usr/bin/env python3
"""lyrics-fetch.py — time-synced lyrics for one track from LRCLIB (https://lrclib.net, free, no key).

Usage: python3 -I lyrics-fetch.py <artist> <title> <album> <duration-seconds>
Prints one JSON line with lyrics, an authoritative miss, or a retryable error.
Answers are cached in ~/.cache/chameleon/lyrics (misses too, for a day) so a track is asked for once.
Only the track's artist / title / album / length leave the machine. Exit 0 always unless the arguments are bad (2).
"""
import hashlib
import importlib.util
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse

_web_spec = importlib.util.spec_from_file_location("web", os.path.join(os.path.dirname(os.path.abspath(__file__)), "web.py"))
web = importlib.util.module_from_spec(_web_spec)
_web_spec.loader.exec_module(web)

API = "https://lrclib.net/api"
UA = "chameleon-shell (quickshell lyrics)"
MISS_TTL = 86400
SAME_LENGTH = 3        # seconds two lengths of the same recording may differ
VERSION = 2            # of a cached answer; older ones may hold the times of another recording and are asked for again


def cache_path(key):
    base = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "chameleon", "lyrics")
    os.makedirs(base, exist_ok=True)
    return os.path.join(base, hashlib.sha1(key.encode("utf-8")).hexdigest() + ".json")


def get(path, params):
    url = API + path + "?" + urllib.parse.urlencode(params)
    try:
        return json.loads(web.read(url, {"User-Agent": UA}, timeout=8).decode("utf-8"))
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return None
        raise


def untime(lrc):
    """The words of timed lyrics without their times."""
    rows = [re.sub(r"^(?:\s*\[[^\]]*\])+", "", row).strip() for row in lrc.splitlines() if not re.match(r"^\s*\[[a-z#]+:", row, re.I)]
    return re.sub(r"<\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?>", "", "\n".join(rows)).strip()


def pick(rec, seconds):
    """What a record gives this song. Its times count only when it is as long as the song: another length is another
    recording, whose words would come too early or too late. Then, and for a song of unknown length, only the words."""
    if not isinstance(rec, dict) or rec.get("instrumental"):
        return None
    synced, plain = rec.get("syncedLyrics") or "", rec.get("plainLyrics") or ""
    if synced and not (seconds > 0 and abs(float(rec.get("duration") or 0) - seconds) <= SAME_LENGTH):
        synced, plain = "", plain or untime(synced)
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
    words = pick(get("/get", params), seconds)
    if words and (words["synced"] or seconds <= 0):
        return words
    hits = get("/search", {"artist_name": artist, "track_name": title}) or []
    hits = [h for h in hits if isinstance(h, dict)]
    if seconds > 0:
        # a wildly different length is a different recording
        hits = [h for h in hits if not h.get("duration") or abs(float(h["duration"]) - seconds) < 20] or hits
        hits.sort(key=lambda h: abs(float(h.get("duration") or 0) - seconds))
    for h in hits:
        found = pick(h, seconds)
        if found and found["synced"]:
            return found
        words = words or found
    return words


def search(artist, title, album, seconds):
    """Words in time with the song if there are any under one of its names, else the words alone."""
    ct, ca = clean(title), clean(album)
    first = re.split(r"\s*(?:,|;|&|\bfeat\.?|\bft\.?)\s*", artist, maxsplit=1, flags=re.I)[0]
    names = [(artist, title, album)]
    if ct and (ct, ca) != (title, album):
        names.append((artist, ct, ca))
    if ct and first and first != artist:
        names.append((first, ct, ""))
    words = None
    for name in names:
        found = lookup(*name, seconds)
        if found and found["synced"]:
            return found
        words = words or found
        if words and seconds <= 0:
            break
    return words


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
    cached = None
    try:
        with open(path, encoding="utf-8") as f:
            cached = json.load(f)
        if cached.get("v") == VERSION and (not cached.get("none") or time.time() - os.path.getmtime(path) < MISS_TTL):
            print(json.dumps(cached))
            return 0
    except (OSError, ValueError, AttributeError):
        cached = None

    try:
        found = search(artist, title, album, seconds)
    except (OSError, ValueError, TypeError):
        # offline: an older answer is better than none
        print(json.dumps(cached if cached and not cached.get("none") else {"error": "Lyrics provider unavailable"}))
        return 0
    out = dict(found or {"none": True}, v=VERSION)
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
