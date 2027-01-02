#!/usr/bin/env python3
"""cover-fetch.py — fast multi-source album cover fetcher (iTunes -> Deezer -> MusicBrainz/CAA).

Usage:
  cover-fetch.py <artist> <album> [title]   -> prints cached JPEG/PNG/WebP path or ""
  cover-fetch.py --daemon                   -> reads JSON lines on stdin, fetches 4x in parallel
  cover-fetch.py --index                    -> prints JSON {key: path} cache index

Covers live in ~/.cache/chameleon/covers/ with an atomic index.json for 0 ms UI lookups.
"""
from concurrent.futures import ThreadPoolExecutor
import hashlib
import importlib.util
import json
import os
import re
import sys
import threading
import time
import urllib.error
import urllib.parse

_web_spec = importlib.util.spec_from_file_location("web", os.path.join(os.path.dirname(os.path.abspath(__file__)), "web.py"))
web = importlib.util.module_from_spec(_web_spec)
_web_spec.loader.exec_module(web)

UA = "chameleon-shell-inkform-music/2.0 (desktop music player)"
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "chameleon", "covers")
INDEX = os.path.join(CACHE, "index.json")
MISS_EXT = ".none2"
MISS_TTL = 86400
NOISE = re.compile(r"\s*[\(\[][^\)\]]*(remaster|flac|mp3|explicit|bonus|deluxe|edition|version|disc|cd\s*\d|live|ost|single|ep)[^\)\]]*[\)\]]", re.I)
FEAT = re.compile(r"\s+(?:feat\.?|ft\.?|featuring)\s+.*$", re.I)
_IDX_LOCK = threading.Lock()
_OUT_LOCK = threading.Lock()


def clean(s):
    return NOISE.sub("", str(s or "")).strip(" -_")


def clean_artist(s):
    a = FEAT.sub("", str(s or "")).strip(" -_,")
    if "&" in a and len(a.split("&")[0].strip()) >= 3:
        return a.split("&")[0].strip()
    return a or str(s or "").strip()


def norm(s):
    return re.sub(r"[^a-z0-9]+", "", clean(s).lower())


def cache_key(artist, album, title=""):
    return "%s\n%s" % (str(artist or "").strip().lower(), norm(album) or norm(title))


def valid_img(data):
    if not data or len(data) < 1024:
        return ""
    if data[:3] == b"\xff\xd8\xff":
        return ".jpg"
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return ".png"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return ".webp"
    return ""


def get(url, raw=False, timeout=5):
    data = web.read(url, {"User-Agent": UA, "Accept": "*/*" if raw else "application/json"}, timeout, web.PICTURE if raw else web.TEXT)
    return data if raw else json.loads(data.decode("utf-8"))


def _match_tokens(wanted, candidate):
    wn, cn = norm(wanted), norm(candidate)
    if not wn or not cn:
        return 0
    if wn == cn:
        return 3
    if wn in cn or cn in wn:
        return 2
    wt = [t for t in re.split(r"[^a-z0-9]+", clean(wanted).lower()) if len(t) > 1]
    if wt and sum(1 for t in wt if t in candidate.lower()) >= max(1, (len(wt) + 1) // 2):
        return 1
    return 0


def _pick_image(urls):
    for u in urls:
        if not u:
            continue
        try:
            data = get(u, raw=True, timeout=6)
            if valid_img(data):
                return data
        except Exception:
            continue
    return b""


def _from_itunes(artist, album, title):
    ca = clean_artist(artist)
    queries = []
    if album:
        queries.append(("album", "%s %s" % (ca, clean(album)), album))
    if title:
        queries.append(("song", "%s %s" % (ca, clean(title)), title))
    saw_ok = False
    for entity, term, want_title in queries:
        try:
            res = get("https://itunes.apple.com/search?" + urllib.parse.urlencode({"term": term, "entity": entity, "limit": 6}), timeout=5)
            saw_ok = True
        except Exception:
            continue
        urls = []
        for item in res.get("results") or []:
            art_score = _match_tokens(ca, item.get("artistName", ""))
            title_field = item.get("collectionName", "") if entity == "album" else item.get("trackName", "")
            tit_score = _match_tokens(want_title, title_field)
            if art_score >= 1 and tit_score >= 1:
                u = (item.get("artworkUrl100") or "").replace("100x100bb", "600x600bb")
                urls.append((-(art_score + tit_score), u))
        urls.sort()
        data = _pick_image([u for _, u in urls[:3]])
        if data:
            return data, saw_ok
    return b"", saw_ok


def _from_deezer(artist, album, title):
    ca = clean_artist(artist)
    queries = []
    if album:
        queries.append(("album", "%s %s" % (ca, clean(album)), album))
    if title:
        queries.append(("track", "%s %s" % (ca, clean(title)), title))
    saw_ok = False
    for kind, q, want_title in queries:
        try:
            res = get("https://api.deezer.com/search/%s?" % kind + urllib.parse.urlencode({"q": q, "limit": 6}), timeout=5)
            saw_ok = True
        except Exception:
            continue
        urls = []
        for item in res.get("data") or []:
            ar_name = (item.get("artist") or {}).get("name", "")
            art_score = _match_tokens(ca, ar_name)
            tit_score = _match_tokens(want_title, item.get("title", ""))
            if art_score >= 1 and tit_score >= 1:
                obj = item if kind == "album" else (item.get("album") or {})
                u = obj.get("cover_big") or obj.get("cover_xl") or obj.get("cover_medium") or ""
                urls.append((-(art_score + tit_score), u))
        urls.sort()
        data = _pick_image([u for _, u in urls[:3]])
        if data:
            return data, saw_ok
    return b"", saw_ok


def candidates(artist, album):
    q = 'releasegroup:"%s" AND artist:"%s"' % (clean(album).replace('"', ""), clean_artist(artist).replace('"', ""))
    groups = get("https://musicbrainz.org/ws/2/release-group/?" + urllib.parse.urlencode({"query": q, "limit": 8, "fmt": "json"}), timeout=6)
    groups = [g for g in groups.get("release-groups") or [] if int(g.get("score", 0)) >= 80]
    groups.sort(key=lambda g: (norm(g.get("title", "")) != norm(album), g.get("primary-type") != "Album", -int(g.get("score", 0))))
    return [g["id"] for g in groups[:4]]


def _from_mb(artist, album):
    if not album:
        return b"", False
    try:
        rgs = candidates(artist, album)
    except Exception:
        return b"", False
    data = _pick_image(["https://coverartarchive.org/release-group/%s/front-500" % rg for rg in rgs])
    return data, True


def fetch_bytes(artist, album, title=""):
    for fn in (_from_itunes, _from_deezer):
        data, _ = fn(artist, album, title)
        if data:
            return data
    if album:
        data, _ = _from_mb(artist, album)
        if data:
            return data
    return b""


def load_index():
    try:
        with open(INDEX, encoding="utf-8") as f:
            raw = json.load(f)
        if isinstance(raw, dict):
            return {k: v for k, v in raw.items() if isinstance(k, str) and (v == "" or (isinstance(v, str) and os.path.isfile(v)))}
    except (OSError, ValueError):
        pass
    return {}


def _save_index_entry(k, path):
    with _IDX_LOCK:
        os.makedirs(CACHE, exist_ok=True)
        idx = load_index()
        if idx.get(k) == path:
            return
        idx[k] = path
        tmp = "%s.tmp.%d" % (INDEX, threading.get_ident())
        try:
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump(idx, f, separators=(",", ":"))
            os.replace(tmp, INDEX)
        except OSError:
            try:
                os.unlink(tmp)
            except OSError:
                pass


def resolve_cover(artist, album, title="", key=None):
    artist, album, title = (str(x or "").strip()[:200] for x in (artist, album, title))
    if not artist or (not album and not title):
        return ""
    k = key or cache_key(artist, album, title)
    os.makedirs(CACHE, exist_ok=True)
    base = os.path.join(CACHE, hashlib.sha1(k.encode("utf-8")).hexdigest())
    for ext in (".jpg", ".png", ".webp"):
        p = base + ext
        if os.path.isfile(p):
            _save_index_entry(k, p)
            return p
    miss_p = base + MISS_EXT
    if os.path.isfile(miss_p) and time.time() - os.path.getmtime(miss_p) < MISS_TTL:
        return ""

    data, saw_ok = b"", False
    for fn in (_from_itunes, _from_deezer):
        data, ok = fn(artist, album, title)
        saw_ok = saw_ok or ok
        if data:
            break
    if not data and album:
        data, ok = _from_mb(artist, album)
        saw_ok = saw_ok or ok

    ext = valid_img(data)
    if data and ext:
        p = base + ext
        tmp = "%s.tmp.%d" % (base, threading.get_ident())
        with open(tmp, "wb") as f:
            f.write(data)
        os.replace(tmp, p)
        try:
            os.unlink(miss_p)
        except OSError:
            pass
        _save_index_entry(k, p)
        return p

    if saw_ok:
        try:
            open(miss_p, "w").close()
        except OSError:
            pass
    return ""


def run_daemon():
    def job(req):
        k = req.get("k") or cache_key(req.get("artist", ""), req.get("album", ""), req.get("title", ""))
        path = resolve_cover(req.get("artist", ""), req.get("album", ""), req.get("title", ""), key=k)
        with _OUT_LOCK:
            sys.stdout.write(json.dumps({"k": k, "path": path}, separators=(",", ":")) + "\n")
            sys.stdout.flush()

    with ThreadPoolExecutor(max_workers=4) as pool:
        while True:
            line = sys.stdin.readline()
            if not line:
                break
            line = line.strip()
            if not line:
                continue
            try:
                req = json.loads(line)
            except ValueError:
                continue
            if req.get("quit"):
                break
            pool.submit(job, req)
    return 0


def main():
    if len(sys.argv) == 2 and sys.argv[1] == "--daemon":
        return run_daemon()
    if len(sys.argv) == 2 and sys.argv[1] == "--index":
        print(json.dumps(load_index(), separators=(",", ":")))
        return 0
    if len(sys.argv) not in (3, 4):
        print("usage: cover-fetch.py <artist> <album> [title] | --daemon | --index", file=sys.stderr)
        return 2
    artist, album = sys.argv[1], sys.argv[2]
    title = sys.argv[3] if len(sys.argv) > 3 else ""
    print(resolve_cover(artist, album, title))
    return 0


if __name__ == "__main__":
    sys.exit(main())
