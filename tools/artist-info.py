#!/usr/bin/env python3
"""artist-info.py — artist bio, photo and discography for Inkform Music's Artist tab.

Usage: artist-info.py <artist name>
Sources (no API key): MusicBrainz (artist, release groups, Wikidata link), Wikidata (the English Wikipedia
title), Wikipedia REST summary (bio + photo). Album covers are Cover Art Archive URLs the QML loads itself.
Only the artist name leaves the machine. Results are cached in ~/.cache/chameleon/artist/ for 30 days
(a miss for 7), so each artist is looked up once.

Prints one JSON line: {name, mbid, type, country, begin, end, disambiguation, tags, bio, image, wiki,
albums: [{title, year, type, mbid, cover}]} or {"none": true}. Exit 2 = network failure ([!] on stderr).
"""
import hashlib, importlib.util, json, os, sys, time, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("cover_fetch", os.path.join(HERE, "cover-fetch.py"))
_cover = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_cover)

UA = "chameleon-shell-inkform-music/1.0 (desktop music player)"
CACHE = os.path.join(os.path.expanduser("~/.cache/chameleon/artist"))
TTL_HIT, TTL_MISS = 30 * 86400, 7 * 86400
VERSION = 3                     # bump when the output changes, so old cache entries refresh
_last_mb = [0.0]


def fetch_file(url, path, timeout=4):
    """Download an image once into the cache; returns the path, or "" when there is none (404) or it failed."""
    if os.path.exists(path):
        return path
    try:
        req = urllib.request.Request(url, headers={"User-Agent": UA})
        with urllib.request.urlopen(req, timeout=timeout) as r:
            data = r.read()
        if not (data[:3] == b"\xff\xd8\xff" or data[:8] == b"\x89PNG\r\n\x1a\n"):
            return ""
        with open(path + ".tmp", "wb") as f:
            f.write(data)
        os.replace(path + ".tmp", path)
        return path
    except Exception:
        return ""


def localize(out):
    # covers and the photo are fetched here, in parallel: fast Cover Art Archive check with iTunes/Deezer fallback
    covers = os.path.join(CACHE, "covers")
    os.makedirs(covers, exist_ok=True)
    jobs = [(al, al["cover"], os.path.join(covers, al["mbid"] + ".jpg")) for al in out["albums"][:40]]
    artist_name = out.get("name", "")
    def resolve_album(j):
        al, url, dst = j
        hit = fetch_file(url, dst, timeout=4)
        if hit:
            return hit
        return _cover.resolve_cover(artist_name, al.get("title", "")) or ""
    with ThreadPoolExecutor(max_workers=8) as ex:
        paths = list(ex.map(resolve_album, jobs))
    for (al, _, _), p in zip(jobs, paths):
        al["cover"] = p
    for al in out["albums"][40:]:
        al["cover"] = ""
    if out.get("image"):
        out["image"] = fetch_file(out["image"], os.path.join(covers, out["mbid"] + "-photo"), timeout=8) or ""
    return out


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=8) as r:
        return json.loads(r.read().decode("utf-8"))


def mb(path, **q):
    # MusicBrainz allows one request a second per client
    wait = 1.05 - (time.time() - _last_mb[0])
    if wait > 0:
        time.sleep(wait)
    _last_mb[0] = time.time()
    q["fmt"] = "json"
    return get("https://musicbrainz.org/ws/2/" + path + "?" + urllib.parse.urlencode(q))


def wiki_title(rels):
    for r in rels or []:
        url = (r.get("url") or {}).get("resource", "")
        if r.get("type") == "wikipedia" and "en.wikipedia.org/wiki/" in url:
            return urllib.parse.unquote(url.rsplit("/wiki/", 1)[1])
    for r in rels or []:
        url = (r.get("url") or {}).get("resource", "")
        if r.get("type") == "wikidata" and "/wiki/Q" in url:
            qid = url.rsplit("/", 1)[1]
            d = get("https://www.wikidata.org/w/api.php?" + urllib.parse.urlencode(
                {"action": "wbgetentities", "ids": qid, "props": "sitelinks", "sitefilter": "enwiki", "format": "json"}))
            link = ((d.get("entities") or {}).get(qid, {}).get("sitelinks") or {}).get("enwiki")
            if link:
                return link.get("title")
    return ""


def lookup(name):
    found = mb("artist/", query='artist:"%s"' % name.replace('"', ""), limit=5).get("artists") or []
    # an exact (case-insensitive) name match first, then MusicBrainz's best score
    exact = [a for a in found if a.get("name", "").lower() == name.lower()]
    pick = (exact or found or [None])[0]
    if not pick or (not exact and int(pick.get("score", 0)) < 90):
        return {"none": True}
    a = mb("artist/" + pick["id"], inc="url-rels+tags")
    out = {
        "name": a.get("name", name), "mbid": a["id"], "type": a.get("type") or "",
        "country": a.get("country") or "", "disambiguation": a.get("disambiguation") or "",
        "begin": (a.get("life-span") or {}).get("begin") or "", "end": (a.get("life-span") or {}).get("end") or "",
        "tags": [t["name"] for t in sorted(a.get("tags") or [], key=lambda t: -t.get("count", 0))[:4]],
        "bio": "", "image": "", "wiki": "", "albums": [],
    }
    groups = mb("release-group", artist=a["id"], type="album|ep", limit=100).get("release-groups") or []
    albums = []
    for g in groups:
        if g.get("secondary-types"):        # skip live albums, compilations, remixes
            continue
        albums.append({"title": g.get("title", ""), "year": (g.get("first-release-date") or "")[:4],
                       "type": g.get("primary-type") or "", "mbid": g["id"],
                       "cover": "https://coverartarchive.org/release-group/%s/front-250" % g["id"]})
    out["albums"] = sorted(albums, key=lambda x: x["year"] or "9999")
    try:
        title = wiki_title(a.get("relations"))
        if title:
            s = get("https://en.wikipedia.org/api/rest_v1/page/summary/" + urllib.parse.quote(title.replace(" ", "_")))
            out["bio"] = s.get("extract") or ""
            out["image"] = ((s.get("thumbnail") or {}).get("source")) or ""
            out["wiki"] = ((s.get("content_urls") or {}).get("desktop") or {}).get("page", "")
    except Exception:
        pass                                 # the bio is optional; MusicBrainz data still shows
    return out


def main():
    if len(sys.argv) < 2 or not sys.argv[1].strip():
        print("[!] artist-info: no artist name", file=sys.stderr)
        return 2
    name = sys.argv[1].strip()[:200]
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, hashlib.sha1(name.lower().encode()).hexdigest() + ".json")
    try:
        with open(path) as f:
            cached = json.load(f)
        age = time.time() - os.path.getmtime(path)
        if cached.get("v") == VERSION and age < (TTL_MISS if cached.get("none") else TTL_HIT):
            print(json.dumps(cached, separators=(",", ":")))
            return 0
    except (OSError, ValueError):
        pass
    try:
        data = lookup(name)
        if not data.get("none"):
            data = localize(data)
        data["v"] = VERSION
    except Exception as e:
        print("[!] artist info unavailable: %s" % e.__class__.__name__, file=sys.stderr)
        return 2
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        json.dump(data, f)
    os.replace(tmp, path)
    print(json.dumps(data, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
