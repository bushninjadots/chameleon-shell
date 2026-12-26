#!/usr/bin/env python3
"""artist-info.py — artist bio, photo and discography for Inkform Music's Artist tab and the Artist wiki widget.

Usage: artist-info.py [--early] <artist name>
Sources (no API key): MusicBrainz (artist, release groups, Wikidata link), Wikidata (the English Wikipedia
title), Wikipedia REST summary (bio + photo) and the article's own words, without its lists and references. Album covers are Cover Art Archive URLs the QML loads itself.
Only the artist name leaves the machine. Results are cached in ~/.cache/chameleon/artist/ for 30 days
(a miss for 7), so each artist is looked up once.

Prints one JSON line: {name, mbid, type, country, from, begin, end, disambiguation, tags, bio, story: [[heading, text]],
members: [{name, does, begin, end, ended}], image, wiki, albums: [{title, year, type, mbid, cover}]} or {"none": true}.
With --early a first line comes before the pictures are fetched, with "early": true and none of them. Exit 2 = network failure ([!] on stderr).
"""
import hashlib, importlib.util, json, os, re, sys, time, urllib.error, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("cover_fetch", os.path.join(HERE, "cover-fetch.py"))
_cover = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_cover)

UA = "chameleon-shell-inkform-music/1.0 (desktop music player)"
CACHE = os.path.join(os.path.expanduser("~/.cache/chameleon/artist"))
TTL_HIT, TTL_MISS = 30 * 86400, 7 * 86400
VERSION = 4                     # bump when the output changes, so old cache entries refresh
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
    with ThreadPoolExecutor(max_workers=12) as ex:
        paths = list(ex.map(resolve_album, jobs))
    for (al, _, _), p in zip(jobs, paths):
        al["cover"] = p
    for al in out["albums"][40:]:
        al["cover"] = ""
    if out.get("image") and not os.path.exists(out["image"]):
        out["image"] = fetch_file(out["image"], os.path.join(covers, out["mbid"] + "-photo"), timeout=8) or ""
    return out


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=8) as r:
        return json.loads(r.read().decode("utf-8"))


def mb(path, **q):
    # MusicBrainz allows one request a second per client, and often says it is busy (503, "Retry-After: 1"): ask again, a little later each time
    q["fmt"] = "json"
    for wait in (0, 1, 2, 3, 5, 8, None):
        pause = 1.05 - (time.time() - _last_mb[0])
        if pause > 0:
            time.sleep(pause)
        _last_mb[0] = time.time()
        try:
            return get("https://musicbrainz.org/ws/2/" + path + "?" + urllib.parse.urlencode(q))
        except urllib.error.HTTPError as e:
            if e.code not in (429, 503) or wait is None:
                raise
            asked = e.headers.get("Retry-After") or ""
            time.sleep(max(wait, min(10, int(asked)) if asked.isdigit() else 0))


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


# what an article ends with, or what the widget shows in its own way
SKIP = re.compile(r"^(references|external links|see also|notes|footnotes|citations|sources|further reading|bibliography|filmography|videography|"
                  r"discography|(selected |studio )?(albums|singles|discography)|awards.*|accolades|(band |current |former )*(members|line-?up).*|personnel|tours.*|concert tours|timeline)$", re.I)


def sections(text, limit=24000):
    """The plain text of an article -> [[heading, words]]; the first one has no heading."""
    out, head, skip, size = [], "", 0, 0
    parts = re.split(r"^(={2,6})\s*(.*?)\s*\1\s*$", text or "", flags=re.M)
    for i in range(0, len(parts), 3):
        if i:
            depth, head = len(parts[i - 2]), parts[i - 1]
            if skip and depth > skip:
                continue
            skip = depth if SKIP.match(head) else 0
            if skip:
                continue
        words = re.sub(r"\n{2,}", "\n", re.sub(r"[ \t]+", " ", parts[i])).strip()
        if not words:
            continue
        if size + len(words) > limit:
            break
        size += len(words)
        out.append([head, words])
    return out


NOT_PLAYED = {"original", "additional", "guest", "minor", "founder", "eponymous", "solo", "live"}


def members(rels):
    """Who is or was in a band (MusicBrainz), those still in it first."""
    who = {}
    for r in rels or []:
        if r.get("type") != "member of band" or r.get("direction") != "backward" or not (r.get("artist") or {}).get("name"):
            continue
        a, begin, end = r["artist"], (r.get("begin") or "")[:4], (r.get("end") or "")[:4]
        m = who.setdefault(a.get("id") or a["name"], {"name": a["name"], "does": [], "begin": begin, "end": "", "ended": True})
        m["does"] += [x for x in r.get("attributes") or [] if x not in NOT_PLAYED and x not in m["does"]]
        m["begin"] = min(filter(None, (m["begin"], begin)), default="")
        m["end"] = max(m["end"], end)
        m["ended"] = m["ended"] and bool(r.get("ended"))
    out = [dict(m, does=m["does"][:4], end=m["end"] if m["ended"] else "") for m in who.values()]
    return sorted(out, key=lambda m: (m["ended"], m["begin"] or "9999"))[:40]


def origin(a):
    names = []
    for k in ("begin-area", "area"):
        n = (a.get(k) or {}).get("name")
        if n and n not in names:
            names.append(n)
    return ", ".join(names)


def _fetch_wiki(rels, mbid):
    """Fetch Wikipedia title, summary, article text, and artist photo concurrently where possible."""
    res = {"bio": "", "story": [], "image": "", "wiki": ""}
    try:
        title = wiki_title(rels)
        if not title:
            return res
        summary_url = "https://en.wikipedia.org/api/rest_v1/page/summary/" + urllib.parse.quote(title.replace(" ", "_"))
        extract_url = "https://en.wikipedia.org/w/api.php?" + urllib.parse.urlencode(
            {"action": "query", "prop": "extracts", "explaintext": 1, "exsectionformat": "wiki", "redirects": 1, "titles": title, "format": "json"})
        with ThreadPoolExecutor(max_workers=2) as ex:
            fs = ex.submit(get, summary_url)
            fd = ex.submit(get, extract_url)
            s = fs.result()
            res["bio"] = s.get("extract") or ""
            res["wiki"] = ((s.get("content_urls") or {}).get("desktop") or {}).get("page", "")
            thumb = ((s.get("thumbnail") or {}).get("source")) or ""
            if thumb:
                covers = os.path.join(CACHE, "covers")
                os.makedirs(covers, exist_ok=True)
                res["image"] = fetch_file(thumb, os.path.join(covers, mbid + "-photo"), timeout=6) or ""
            d = fd.result()
            res["story"] = sections(next(iter(((d.get("query") or {}).get("pages") or {}).values()), {}).get("extract"))
    except Exception:
        pass                                 # the bio is optional; MusicBrainz data still shows
    return res


def _fetch_albums(mbid):
    groups = mb("release-group", artist=mbid, type="album|ep", limit=100).get("release-groups") or []
    albums = []
    for g in groups:
        if g.get("secondary-types"):        # skip live albums, compilations, remixes
            continue
        albums.append({"title": g.get("title", ""), "year": (g.get("first-release-date") or "")[:4],
                       "type": g.get("primary-type") or "", "mbid": g["id"],
                       "cover": "https://coverartarchive.org/release-group/%s/front-250" % g["id"]})
    return sorted(albums, key=lambda x: x["year"] or "9999")


def lookup(name, on_early=None):
    found = mb("artist/", query='artist:"%s"' % name.replace('"', ""), limit=5).get("artists") or []
    # an exact (case-insensitive) name match first, then MusicBrainz's best score
    exact = [a for a in found if a.get("name", "").lower() == name.lower()]
    pick = (exact or found or [None])[0]
    if not pick or (not exact and int(pick.get("score", 0)) < 90):
        return {"none": True}
    a = mb("artist/" + pick["id"], inc="url-rels+artist-rels+tags")
    out = {
        "name": a.get("name", name), "mbid": a["id"], "type": a.get("type") or "",
        "country": a.get("country") or "", "from": origin(a), "disambiguation": a.get("disambiguation") or "",
        "begin": (a.get("life-span") or {}).get("begin") or "", "end": (a.get("life-span") or {}).get("end") or "",
        "tags": [t["name"] for t in sorted(a.get("tags") or [], key=lambda t: -t.get("count", 0))[:4]],
        "bio": "", "story": [], "members": members(a.get("relations")), "image": "", "wiki": "", "albums": [],
    }
    # Run MusicBrainz discography in parallel with Wikipedia summary, article text, and artist photo.
    with ThreadPoolExecutor(max_workers=2) as ex:
        f_albums = ex.submit(_fetch_albums, a["id"])
        w = _fetch_wiki(a.get("relations"), a["id"])
        out.update(w)
        if on_early:
            on_early(dict(out, early=True, albums=[]))
        out["albums"] = f_albums.result()
    return out


def main():
    early = "--early" in sys.argv[1:2]
    if early:
        del sys.argv[1]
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
        emit_early = (lambda d: print(json.dumps(d, separators=(",", ":")), flush=True)) if early else None
        data = lookup(name, on_early=emit_early)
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
