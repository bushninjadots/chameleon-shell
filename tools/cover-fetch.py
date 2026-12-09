#!/usr/bin/env python3
"""cover-fetch.py — album cover for Inkform Music when the files carry none, from MusicBrainz + Cover Art Archive.

Usage: cover-fetch.py <artist> <album>
Prints one line: the path of the cached cover (JPEG), or "" when none was found. Exit 0, or 2 on bad arguments.
Covers are cached in ~/.cache/chameleon/covers/ for good (a miss is retried after 7 days). Only the artist and
album names leave the machine (to musicbrainz.org and coverartarchive.org).
"""
import hashlib, json, os, re, sys, time, urllib.parse, urllib.request

UA = "chameleon-shell-inkform-music/1.0 (desktop music player)"
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "chameleon", "covers")
MISS_TTL = 7 * 86400
NOISE = re.compile(r"\s*[\(\[][^\)\]]*(remaster|flac|mp3|explicit|bonus|deluxe|edition|version|disc|cd\s*\d)[^\)\]]*[\)\]]", re.I)


def clean(s):
    return NOISE.sub("", s).strip(" -_")


def get(url, raw=False):
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "*/*" if raw else "application/json"})
    with urllib.request.urlopen(req, timeout=10) as r:
        data = r.read()
    return data if raw else json.loads(data.decode("utf-8"))


def norm(s):
    return re.sub(r"[^a-z0-9]+", "", clean(s).lower())


def candidates(artist, album):
    q = 'releasegroup:"%s" AND artist:"%s"' % (clean(album).replace('"', ""), artist.replace('"', ""))
    groups = get("https://musicbrainz.org/ws/2/release-group/?" + urllib.parse.urlencode({"query": q, "limit": 8, "fmt": "json"}))
    groups = [g for g in groups.get("release-groups") or [] if int(g.get("score", 0)) >= 80]
    # exact title matches first, then studio albums before singles / compilations
    groups.sort(key=lambda g: (norm(g.get("title", "")) != norm(album), g.get("primary-type") != "Album", -int(g.get("score", 0))))
    return [g["id"] for g in groups[:4]]


def main():
    if len(sys.argv) != 3:
        print("usage: cover-fetch.py <artist> <album>", file=sys.stderr)
        return 2
    artist, album = (a.strip()[:200] for a in sys.argv[1:])
    if not artist or not album:
        print("")
        return 0
    os.makedirs(CACHE, exist_ok=True)
    base = os.path.join(CACHE, hashlib.sha1(("%s\n%s" % (artist.lower(), norm(album))).encode()).hexdigest())
    if os.path.exists(base + ".jpg"):
        print(base + ".jpg")
        return 0
    if os.path.exists(base + ".none") and time.time() - os.path.getmtime(base + ".none") < MISS_TTL:
        print("")
        return 0
    try:
        for rg in candidates(artist, album):
            try:
                img = get("https://coverartarchive.org/release-group/%s/front-500" % rg, raw=True)
            except Exception:
                continue                     # this release group has no cover: try the next
            if img[:3] == b"\xff\xd8\xff" or img[:8] == b"\x89PNG\r\n\x1a\n":
                tmp = base + ".tmp"
                with open(tmp, "wb") as f:
                    f.write(img)
                os.replace(tmp, base + ".jpg")
                print(base + ".jpg")
                return 0
    except Exception:
        print("")                            # offline: don't cache the miss
        return 0
    open(base + ".none", "w").close()
    print("")
    return 0


if __name__ == "__main__":
    sys.exit(main())
