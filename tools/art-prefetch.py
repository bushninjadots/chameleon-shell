#!/usr/bin/env python3
"""art-prefetch.py — find cover art for every library song that has none of its own.

Usage: art-prefetch.py [--dry] [--limit N]
For each song MPD knows: the embedded / folder picture first (mpd.py art_for). When there is none, look it up
online, in this order: the album (MusicBrainz release group + Cover Art Archive), the song itself (a MusicBrainz
recording search on artist + title, then the cover of a release it is on), and last the artist's photo
(tools/artist-info.py). A hit is saved in the same cache mpd.py reads (~/.cache/chameleon/mpd-art), so the shell
shows it with no other change. Only artist, album and song names leave the machine. MusicBrainz is asked at most
once a second; each artist/album/song is asked once per run.
Progress goes to stderr; stdout gets one JSON line: {songs, had, embedded, album, song, artist, none}.
"""
import hashlib, importlib.util, json, os, re, subprocess, sys, time, urllib.error, urllib.parse, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mpd  # noqa: E402

UA = "chameleon-shell-inkform-music/1.0 (desktop music player)"
_last = [0.0]


def _load(name, file):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, file))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


cover = _load("cover_fetch", "cover-fetch.py")


def mb(path, **q):
    q["fmt"] = "json"
    url = "https://musicbrainz.org/ws/2/%s?%s" % (path, urllib.parse.urlencode(q))
    for attempt in range(5):
        mb_wait()
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/json"})
            with urllib.request.urlopen(req, timeout=15) as r:
                return json.loads(r.read().decode("utf-8"))
        except OSError as e:          # 503 = throttled, or a dropped connection: back off and retry
            if (isinstance(e, urllib.error.HTTPError) and e.code != 503) or attempt == 4:
                raise
            time.sleep(2 ** (attempt + 1))


def image(url):
    try:
        req = urllib.request.Request(url, headers={"User-Agent": UA})
        with urllib.request.urlopen(req, timeout=15) as r:
            data = r.read()
    except Exception:
        return b""
    return data if data[:3] == b"\xff\xd8\xff" or data[:8] == b"\x89PNG\r\n\x1a\n" else b""


def q(s):
    return s.replace('"', "").replace("\\", "")


def by_album(artist, album):
    fast = cover.fetch_bytes(artist, album)
    if fast:
        return fast
    mb_wait()
    for rg in cover.candidates(artist, album):
        data = image("https://coverartarchive.org/release-group/%s/front-500" % rg)
        if data:
            return data
    return b""


def mb_wait():
    """cover.candidates() calls MusicBrainz itself: keep it inside the same one-a-second budget."""
    wait = 1.1 - (time.time() - _last[0])
    if wait > 0:
        time.sleep(wait)
    _last[0] = time.time()


def by_song(artist, title):
    fast = cover.fetch_bytes(artist, "", title)
    if fast:
        return fast
    r = mb("recording/", query='recording:"%s" AND artist:"%s"' % (q(title), q(artist)), limit=10)
    groups = []
    for rec in r.get("recordings") or []:
        if int(rec.get("score", 0)) < 85:
            continue
        rels = rec.get("releases") or []
        # studio albums first, then singles/EPs, compilations last
        rels.sort(key=lambda x: {"Album": 0, "Single": 1, "EP": 1}.get((x.get("release-group") or {}).get("primary-type"), 2)
                  + (2 if (x.get("release-group") or {}).get("secondary-types") else 0))
        for rel in rels:
            g = (rel.get("release-group") or {}).get("id")
            if g and g not in groups:
                groups.append(g)
    for g in groups[:5]:
        data = image("https://coverartarchive.org/release-group/%s/front-500" % g)
        if data:
            return data
    return b""


def by_artist(artist):
    try:
        out = subprocess.run(["python3", "-I", os.path.join(HERE, "artist-info.py"), artist],
                             capture_output=True, text=True, timeout=120).stdout.strip()
        path = (json.loads(out or "{}") or {}).get("image") or ""
    except (subprocess.TimeoutExpired, ValueError):
        return b""
    if path and os.path.exists(path):
        with open(path, "rb") as fh:
            return fh.read()
    return b""


def names(d):
    """(artist, title) from the tags, else from an "Artist - Title" file name."""
    artist, title = (d.get("Artist") or "").strip(), (d.get("Title") or "").strip()
    if artist.lower() == "unknown artist":
        artist = ""
    if not artist or not title:
        stem = mpd.clean_file_title(d["file"])
        old = re.match(r"^\d{1,4} - (.+) - ([^-]+)$", os.path.splitext(os.path.basename(d["file"]))[0])
        parts = stem.split(" - ")
        if old:                       # the old "1038 - Title - Artist" naming
            artist, title = artist or old.group(2).strip(), title or old.group(1).strip()
        elif len(parts) >= 2:
            artist, title = artist or parts[0].strip(), title or " - ".join(parts[1:]).strip()
        else:
            title = title or stem
    title = re.sub(r"\s*[\(\[][^\)\]]*(official|video|audio|lyric|visuali[sz]er|hd|4k|remaster)[^\)\]]*[\)\]]", "", title, flags=re.I)
    return artist, title.strip()


def guess_artists(items):
    """Untagged songs with no artist in their name: ask MusicBrainz who recorded each title, and keep an artist only
    when it also recorded at least two of the other untagged titles (an album rip shares one artist)."""
    cands = {}
    known_artists = sorted(set(load_guesses().values()))
    for d, _ in items:
        title = names(d)[1]
        try:
            hit = next((a for a in known_artists              # a sibling's artist recorded this title too
                        if any(int(r.get("score", 0)) >= 90 for r in
                               mb("recording/", query='recording:"%s" AND artist:"%s"' % (q(title), q(a)), limit=3).get("recordings") or [])), "")
            if hit:
                cands[d["file"]] = {hit}
                continue
            r = mb("recording/", query='recording:"%s"' % q(title), limit=25)
        except OSError as e:
            print("[!] artist guess for %s: %s" % (title, e), file=sys.stderr)
            continue
        cands[d["file"]] = set(ac.get("name", "") for rec in r.get("recordings") or [] if int(rec.get("score", 0)) >= 90
                               for ac in rec.get("artist-credit") or [] if isinstance(ac, dict))
    known = load_guesses()
    count = {}
    for a in known.values():                 # earlier runs' guesses count too (those songs have art now)
        count[a] = count.get(a, 0) + 1
    for s in cands.values():
        for a in s:
            count[a] = count.get(a, 0) + 1
    out = {}
    for f, s in cands.items():
        best = max(s, key=lambda a: count[a], default="")
        if best and count[best] >= 3:
            out[f] = best
    save_guesses(dict(known, **out))
    return out


GUESSES = os.path.join(mpd.ART_DIR, "guessed-artists.json")


def load_guesses():
    try:
        with open(GUESSES, encoding="utf-8") as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return {}


def save_guesses(g):
    tmp = GUESSES + ".tmp"
    with open(tmp, "w", encoding="utf-8") as fh:
        json.dump(g, fh)
    os.replace(tmp, GUESSES)


def main():
    dry = "--dry" in sys.argv
    retry_misses = "--retry-misses" in sys.argv
    limit = int(sys.argv[sys.argv.index("--limit") + 1]) if "--limit" in sys.argv else 0
    m = mpd.Mpd()
    rows = mpd.songs(m.cmd("listallinfo"))
    stats = {"songs": len(rows), "had": 0, "embedded": 0, "album": 0, "song": 0, "artist": 0, "none": 0}
    memo = {}
    todo = []
    for d in rows:
        stem = os.path.join(mpd.ART_DIR, hashlib.sha1(d["file"].encode("utf-8")).hexdigest()[:20])
        if os.path.exists(stem + ".jpg") or os.path.exists(stem + ".png"):
            stats["had"] += 1
            continue
        if (retry_misses or not os.path.exists(stem + ".none")) and mpd.art_for(m, d["file"]):
            stats["embedded"] += 1
            continue
        todo.append((d, stem))
    print("%d songs need art online" % len(todo), file=sys.stderr)
    nameless = [(d, s) for d, s in todo if not names(d)[0]]
    guessed = guess_artists(nameless) if nameless and not dry else {}
    if guessed:
        print("guessed artists: %s" % sorted(set(guessed.values())), file=sys.stderr)
    if dry:
        print(json.dumps(dict(stats, todo=len(todo))))
        return 0
    for i, (d, stem) in enumerate(todo[:limit or None]):
        artist, title = names(d)
        artist = artist or guessed.get(d["file"], "")
        album = (d.get("Album") or "").strip()
        data, how = b"", "none"
        try:
            for kind, key, fn in (("album", (artist, album), by_album), ("song", (artist, title), by_song),
                                  ("artist", (artist,), by_artist)):
                if not artist or not all(key):
                    continue
                k = (kind,) + tuple(s.lower() for s in key)
                if k not in memo:
                    memo[k] = fn(*key)
                if memo[k]:
                    data, how = memo[k], kind
                    break
        except OSError as e:          # offline / MusicBrainz down: stop, keep what we have
            print("[!] network: %s" % e, file=sys.stderr)
            break
        stats[how] += 1
        if data:
            tmp = stem + ".tmp"
            with open(tmp, "wb") as fh:
                fh.write(data)
            os.replace(tmp, stem + (".png" if data[:4] == b"\x89PNG" else ".jpg"))
            try:
                os.remove(stem + ".none")
            except OSError:
                pass
        print("%4d/%d %-7s %s — %s" % (i + 1, len(todo), how, artist, title), file=sys.stderr, flush=True)
    print(json.dumps(stats))
    return 0


if __name__ == "__main__":
    sys.exit(main())
