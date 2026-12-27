#!/usr/bin/env python3
"""mpd.py — the Inkform Music player's MPD backend: speaks the MPD protocol over a socket (stdlib only).

Usage: python3 -I tools/mpd.py <verb> [args...]   → one JSON line on stdout; errors on stderr, exit 2 if MPD is down.
Read:   status | position (seconds into the song, and when that was) | queue [start] [count] | playlists | playlist <name> (first 300 + total) | artist <name> | album <album> <artist> | liked <file>
        | songs [offset] [limit] [query] (A-Z page of the library) | favs (liked songs) | arts <file>... (cover paths cached under ~/.cache/chameleon/mpd-art)
        | idle (blocks until something changes)
Write:  playid <id> | playfile <file> | addnext <file> | replace <start> <file...> | movenext <id> | remove <id> | move <id> <target-id> <version> <current-id> | loadplay <playlist> | addto <playlist> <file> | like <file> <on|off>
Host/port come from MPD_HOST / MPD_PORT (default 127.0.0.1:6600). Every argument is quoted for the protocol, never
passed to a shell.
"""
import hashlib, json, os, socket, sys, re, tempfile, threading, time

HOST = os.environ.get("MPD_HOST", "127.0.0.1").split("@")[-1]
PORT = int(os.environ.get("MPD_PORT", "6600"))
ART_DIR = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "chameleon", "mpd-art")
ART_MISS_TTL = 7 * 86400
RATING = "rating"            # sticker name; "10" = liked (same scale ncmpcpp/myMPD use)


def quote(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


class Mpd:
    def __init__(self):
        self.s = socket.create_connection((HOST, PORT), timeout=10)
        self.f = self.s.makefile("rb")
        hello = self.f.readline().decode("utf-8", "replace")
        if not hello.startswith("OK MPD"):
            raise IOError("not an MPD server")

    def cmd(self, name, *args):
        line = name + "".join(" " + quote(a) for a in args) + "\n"
        self.s.sendall(line.encode("utf-8"))
        return self.read()

    def read(self):
        pairs = []
        while True:
            raw = self.f.readline()
            if not raw:
                raise IOError("connection closed")
            line = raw.decode("utf-8", "replace").rstrip("\n")
            if line == "OK":
                return pairs
            if line.startswith("ACK"):
                raise LookupError(line)
            if line.startswith("binary: "):
                n = int(line[8:])
                data = self.f.read(n)
                self.f.read(1)
                pairs.append(("binary", data))
                continue
            k, _, v = line.partition(": ")
            pairs.append((k, v))


def songs(pairs):
    """Split a flat key/value list into song dicts at each 'file' key."""
    out, cur = [], None
    for k, v in pairs:
        if k == "file":
            cur = {"file": v}
            out.append(cur)
        elif cur is not None:
            cur[k] = v
    return out


def track(d):
    t = d.get("duration") or d.get("Time") or "0"
    title, artist = display_tags(d)
    return {
        "file": d.get("file", ""),
        "title": title,
        "artist": artist,
        "album": d.get("Album") or "",
        "date": d.get("Date") or "",
        "time": round(float(t or 0), 1),
        "pos": int(d["Pos"]) if "Pos" in d else -1,
        "id": int(d["Id"]) if "Id" in d else -1,
    }


def song_item(d):
    """Compact SONGS/FAVS row: file, title, artist, album, duration (seconds)."""
    f = d.get("file", "")
    t = d.get("duration") or d.get("Time") or "0"
    try:
        duration = round(float(t or 0), 1)
    except (TypeError, ValueError):
        duration = 0.0
    title, artist = display_tags(d)
    return {
        "file": f,
        "title": title,
        "artist": artist,
        "album": d.get("Album") or "",
        "duration": duration,
    }


TRACK_PREFIX = re.compile(r"^\s*\d{1,3}(?:[-.]\d{1,3})?(?:\s*[-._)]\s*|\s+)(?=\S)")
LEGACY_NAME = re.compile(r"^\s*\d{4,}\s+-\s+(.+?)\s+-\s+(.+)$")


def display_tags(track):
    artist = track.get("Artist") or track.get("AlbumArtist") or ""
    tagged = track.get("Title") or ""
    title = tagged or clean_file_title(track.get("file", ""))
    old_name = LEGACY_NAME.fullmatch(title)
    if old_name and (not artist or artist.casefold() == old_name[2].casefold()):
        return old_name[1].strip(), artist or old_name[2].strip()
    return title, artist


def clean_file_title(f):
    """An untagged file's title from its name: "01 - The_Link.flac" -> "The Link"."""
    stem = os.path.splitext(os.path.basename(f))[0]
    stem = re.sub(r"\.(flac|mp3)\.\d+ kbps$", "", stem, flags=re.I)
    stem = re.sub(r"\s*\[[\w-]{6,}\]$", "", stem)        # yt-dlp / SoundCloud ids: "Song [7wNyotJ3T_w]"
    return TRACK_PREFIX.sub("", stem).replace("_", " ").strip() or stem


def title_key(title):
    """A-Z sort key that ignores case, punctuation and a leading track number ("01. The! Song" == "the song")."""
    text = TRACK_PREFIX.sub("", str(title or "")).casefold()
    key = "".join(ch for ch in text if ch.isalnum())
    return key or text


def songs_page(rows, offset=0, limit=50, query=""):
    """Filter title/artist/album, sort A-Z by title, then page one JSON shape."""
    items = [song_item(d) for d in rows]
    q = (query or "").strip().casefold()
    if q:
        items = [it for it in items
                 if q in it["title"].casefold() or q in it["artist"].casefold() or q in it["album"].casefold()]
    items.sort(key=lambda it: title_key(it["title"]))
    offset = max(0, int(offset or 0))
    limit = max(0, int(50 if limit in (None, "") else limit))
    return {"total": len(items), "offset": offset, "items": items[offset:offset + limit]}


def library_rows(m):
    """Reuse the complete library until MPD reports a database update."""
    stats = dict(m.cmd("stats"))
    revision = [stats.get(key) for key in ("db_update", "songs", "db_playtime")]
    directory = os.path.dirname(ART_DIR)
    key = hashlib.sha256(f"{HOST}:{PORT}".encode()).hexdigest()[:16]
    path = os.path.join(directory, f"mpd-library-{key}.json")
    if revision[0] is not None:
        try:
            with open(path, encoding="utf-8") as handle:
                cached = json.load(handle)
            if cached["revision"] == revision and isinstance(cached["rows"], list):
                return cached["rows"]
        except (OSError, ValueError, TypeError, KeyError):
            pass
    rows = songs(m.cmd("listallinfo"))
    if revision[0] is not None and dict(m.cmd("stats")).get("db_update") == revision[0]:
        temp = None
        try:
            os.makedirs(directory, exist_ok=True)
            with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=directory, delete=False) as handle:
                temp = handle.name
                json.dump({"revision": revision, "rows": rows}, handle, separators=(",", ":"))
            os.replace(temp, path)
        except OSError:
            if temp:
                try:
                    os.unlink(temp)
                except OSError:
                    pass
    return rows


def liked_files(m):
    """Files carrying the liked sticker (rating=10), the same rule the artist verb uses."""
    out, cur = set(), ""
    try:
        pairs = m.cmd("sticker", "find", "song", "", RATING)
    except LookupError:
        return out
    for k, v in pairs:
        if k == "file":
            cur = v
        elif k == "sticker" and cur and v.endswith("=10"):
            out.add(cur)
    return out


def favs_items(rows, liked):
    """Liked files as SONGS rows, A-Z; a sticker on a file no longer in the library still keeps its filename."""
    by_file = {d.get("file", ""): d for d in rows}
    items = [song_item(by_file.get(f, {"file": f})) for f in liked]
    items.sort(key=lambda it: title_key(it["title"]))
    return items


def status(m):
    st = dict(m.cmd("status"))
    return {
        "state": st.get("state", "stop"), "song": int(st.get("song", -1)), "songid": int(st.get("songid", -1)),
        "length": int(st.get("playlistlength", 0)), "random": st.get("random") == "1", "repeat": st.get("repeat") == "1",
        "version": int(st.get("playlist", -1)),
        "single": st.get("single") == "1", "elapsed": float(st.get("elapsed", 0) or 0), "duration": float(st.get("duration", 0) or 0),
    }


def queue_ids(m):
    return [int(song["Id"]) for song in songs(m.cmd("playlistinfo"))]


def music_roots(m):
    """Where the library lives, to turn a playlist's absolute paths into library URIs: MPD's own answer (local socket
    clients only), then mpd.conf's music_directory, then ~/Music."""
    roots = []
    try:
        roots.append(dict(m.cmd("config")).get("music_directory", ""))
    except LookupError:
        pass
    for conf in (os.path.expanduser("~/.config/mpd/mpd.conf"), os.path.expanduser("~/.mpdconf"), "/etc/mpd.conf"):
        try:
            with open(conf, encoding="utf-8") as fh:
                for line in fh:
                    mt = re.match(r'\s*music_directory\s+"([^"]+)"', line)
                    if mt:
                        roots.append(os.path.expanduser(mt.group(1)))
        except OSError:
            continue
    roots.append(os.path.expanduser("~/Music"))
    return [r.rstrip("/") for r in roots if r]


def library_files(m):
    """Every file URI in the library (one listall)."""
    return set(v for k, v in m.cmd("listall") if k == "file")


def library_uri(f, roots):
    """A playlist entry as a library URI: "/home/me/Music/a.flac" -> "a.flac" (other paths and URLs unchanged)."""
    if f.startswith("/"):
        for r in roots:
            if f.startswith(r + "/"):
                return f[len(r) + 1:]
    return f


def replace_queue(m, files, start=0):
    if not files:
        raise LookupError("the replacement playlist is empty")
    previous = queue_ids(m)
    staged = []
    try:
        for file in files:
            staged.append(int(dict(m.cmd("addid", file))["Id"]))
        if queue_ids(m) != previous + staged:
            raise LookupError("the queue changed while preparing the replacement")
        m.cmd("playid", staged[max(0, min(start, len(staged) - 1))])
    except LookupError:
        for song_id in staged:
            try:
                m.cmd("deleteid", song_id)
            except LookupError:
                pass  # Another client already removed this entry.
        raise
    for song_id in previous:
        try:
            m.cmd("deleteid", song_id)
        except LookupError:
            if song_id in queue_ids(m):
                raise
    return {"ok": True, "count": len(staged)}


def art_for(m, f):
    os.makedirs(ART_DIR, exist_ok=True)
    stem = os.path.join(ART_DIR, hashlib.sha1(f.encode("utf-8")).hexdigest()[:20])
    for ext in (".jpg", ".png", ".none"):
        if ext != ".none" and os.path.isfile(stem + ext):
            return stem + ext
        if ext == ".none":
            try:
                if time.time() - os.path.getmtime(stem + ext) < ART_MISS_TTL:
                    return ""
            except FileNotFoundError:
                pass
    for verb in ("readpicture", "albumart"):
        data, off, size, kind = b"", 0, None, ""
        try:
            while size is None or off < size:
                pairs = m.cmd(verb, f, off)
                d = {k: v for k, v in pairs if k != "binary"}
                chunk = next((v for k, v in pairs if k == "binary"), b"")
                if not chunk:
                    break
                size = int(d.get("size", 0)); kind = d.get("type", kind); data += chunk; off += len(chunk)
        except LookupError:
            continue
        if data:
            ext = ".png" if (kind == "image/png" or data[:4] == b"\x89PNG") else ".jpg"
            with open(stem + ext, "wb") as fh:
                fh.write(data)
            return stem + ext
    open(stem + ".none", "w").close()   # remember "no art" so the next look-up is free
    return ""


def run(argv):
    if not argv:
        raise SystemExit("usage: mpd.py <verb> [args...]")
    verb, a = argv[0], argv[1:]
    m = Mpd()
    if verb == "status":
        return status(m)
    if verb == "position":
        before = time.time()
        pos = status(m)["elapsed"]
        return {"pos": pos, "at": round((before + time.time()) * 500)}
    if verb == "queue":
        start = int(a[0]) if a else 0
        count = int(a[1]) if len(a) > 1 else 200
        st = status(m)
        rows = [track(s) for s in songs(m.cmd("playlistinfo", "%d:%d" % (start, start + count)))] if st["length"] else []
        return {"status": st, "start": start, "tracks": rows}
    if verb == "songs":
        offset = int(a[0]) if len(a) > 0 and a[0] else 0
        limit = int(a[1]) if len(a) > 1 and a[1] else 50
        query = " ".join(a[2:]).strip() if len(a) > 2 else ""
        return songs_page(library_rows(m), offset, limit, query)
    if verb == "favs":
        return favs_items(library_rows(m), liked_files(m))
    if verb == "playlists":
        # stored playlists (writable: Add appends to them) + .m3u files at the top of the music directory (read-only)
        out, seen, roots = [], set(), music_roots(m)
        db = library_files(m)
        for stored, pairs in ((True, m.cmd("listplaylists")), (False, m.cmd("lsinfo", ""))):
            for k, v in pairs:
                if k != "playlist" or v in seen:
                    continue
                seen.add(v)
                files = [library_uri(vv, roots) for kk, vv in m.cmd("listplaylist", v) if kk == "file"]
                ok = [f for f in files if f in db or "://" in f]
                out.append({"name": v, "count": len(ok), "missing": len(files) - len(ok), "stored": stored, "first": ok[0] if ok else ""})
        return sorted(out, key=lambda p: p["name"].lower())
    if verb == "playlist":
        rows = songs(m.cmd("listplaylistinfo", a[0]))
        return {"total": len(rows), "tracks": [track(s) for s in rows[:300]]}
    if verb == "album":
        album, artist = a[0], (a[1] if len(a) > 1 else "")
        rows = songs(m.cmd("find", "album", album, "albumartist", artist)) if artist else []
        if not rows:
            rows = songs(m.cmd("find", "album", album, "artist", artist) if artist else m.cmd("find", "album", album))
        rows.sort(key=lambda d: (int((d.get("Disc") or "0").split("/")[0] or 0), int((d.get("Track") or "0").split("/")[0] or 0)))
        return [dict(track(d), track_no=(d.get("Track") or "").split("/")[0]) for d in rows]
    if verb == "artist":
        # the artist's albums in the local library (album artist or track artist) + how many tracks are liked
        name = a[0]
        rows = songs(m.cmd("find", "albumartist", name)) + songs(m.cmd("find", "artist", name))
        seen, albums = set(), {}
        for d in rows:
            if d["file"] in seen:
                continue
            seen.add(d["file"])
            key = d.get("Album") or ""
            al = albums.setdefault(key, {"album": key, "count": 0, "time": 0.0, "date": "", "first": d["file"], "files": []})
            al["count"] += 1
            al["time"] += float(d.get("duration") or d.get("Time") or 0)
            al["date"] = al["date"] or (d.get("Date") or "")[:4]
            al["files"].append(d["file"])
        liked = liked_files(m)
        out = sorted(albums.values(), key=lambda x: (x["date"] or "9999", x["album"].lower()))
        for al in out:
            al["time"] = round(al["time"])
            al["files"] = al["files"][:300]
        return {"tracks": len(seen), "liked": len(seen & liked), "albums": out}
    if verb == "liked":
        try:
            pairs = m.cmd("sticker", "get", "song", a[0], RATING)
            val = dict(pairs).get("sticker", "")
            return {"file": a[0], "liked": val.endswith("=10")}
        except LookupError:
            return {"file": a[0], "liked": False}
    if verb == "arts":
        return {f: art_for(m, f) for f in a[:60]}
    if verb == "idle":
        m.s.settimeout(None)
        changed = [v for k, v in m.cmd("idle", "player", "playlist", "stored_playlist", "sticker", "options", "database") if k == "changed"]
        return {"changed": changed}
    if verb == "playfile":
        # insert right after the current song and play it: the queue is never cleared for a single track
        st = status(m)
        pairs = m.cmd("addid", a[0], "+0") if st["song"] >= 0 else m.cmd("addid", a[0])
        new_id = int(dict(pairs).get("Id", -1))
        if new_id >= 0:
            m.cmd("playid", new_id)
        return {"ok": new_id >= 0, "id": new_id}
    if verb == "addnext":
        # queue a song right after the current one, without interrupting what plays
        st = status(m)
        pairs = m.cmd("addid", a[0], "+0") if st["song"] >= 0 else m.cmd("addid", a[0])
        return {"ok": True, "id": int(dict(pairs).get("Id", -1))}
    if verb == "replace":
        # an album from the Album tab: the queue becomes these files, playing the one at index a[0]
        return replace_queue(m, a[1:301], int(a[0]))
    if verb == "playid":
        m.cmd("playid", int(a[0])); return {"ok": True}
    if verb == "movenext":
        # a song already in the queue plays after the current one
        st = status(m)
        if st["song"] < 0:
            m.cmd("moveid", int(a[0]), 0)           # nothing is current: first in line
        elif int(a[0]) != st["songid"]:
            m.cmd("moveid", int(a[0]), "+0")
        return {"ok": True}
    if verb == "remove":
        # take one song off the queue; the one playing goes on
        m.cmd("deleteid", int(a[0])); return {"ok": True}
    if verb == "move":
        source, target, version, current = map(int, a)
        destination = dict(m.cmd("playlistid", target)).get("Pos")
        live = status(m)
        if destination is None or (live["version"], live["songid"]) != (version, current):
            raise LookupError("the queue changed during the drag")
        m.cmd("moveid", source, int(destination))
        return {"ok": True}
    if verb == "loadplay":
        roots = music_roots(m)
        files = [library_uri(value, roots) for key, value in m.cmd("listplaylist", a[0]) if key == "file"]
        db = library_files(m)
        return replace_queue(m, [f for f in files if f in db or "://" in f])     # skip entries whose file is gone
    if verb == "addto":
        m.cmd("playlistadd", a[0], a[1]); return {"ok": True}
    if verb == "like":
        if a[1] == "on":
            m.cmd("sticker", "set", "song", a[0], RATING, "10")
        else:
            try:
                m.cmd("sticker", "delete", "song", a[0], RATING)
            except LookupError:
                pass
        return {"file": a[0], "liked": a[1] == "on"}
    raise SystemExit("unknown verb: " + verb)


if __name__ == "__main__":
    if sys.argv[1:2] == ["idle"]:
        _ppid = os.getppid()
        def _watch_parent():
            while True:
                time.sleep(5)
                if os.getppid() != _ppid:
                    os._exit(0)
        threading.Thread(target=_watch_parent, daemon=True).start()
    try:
        print(json.dumps(run(sys.argv[1:]), separators=(",", ":")))
    except (OSError, IOError) as e:
        print("[!] MPD not reachable on %s:%d (%s)" % (HOST, PORT, e), file=sys.stderr)
        sys.exit(2)
    except LookupError as e:
        print("[!] MPD refused: %s" % e, file=sys.stderr)
        sys.exit(4)
