#!/usr/bin/env python3
"""mpd-check.py — pure-function checks for the SONGS/FAVS verbs in tools/mpd.py.

Read-only: imports the module (which never connects at import time) and exercises the
sorting, filtering, paging and item shape. Never touches MPD, the queue or stickers.
Run: python3 -I tools/mpd-check.py
"""
import importlib.util
import os
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("cham_mpd", os.path.join(HERE, "mpd.py"))
mpd = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mpd)

failed = 0


def check(name, cond, extra=None):
    global failed
    if cond:
        print("PASS " + name)
    else:
        failed += 1
        print("FAIL " + name + ("" if extra is None else " :: " + repr(extra)))


# ── item shape ──
item = mpd.song_item({"file": "a/b/01 Track.mp3", "Title": "Song!", "Artist": "A",
                      "Album": "Al", "duration": "123.456"})
check("song_item has exactly the SONGS row keys",
      set(item) == {"file", "title", "artist", "album", "duration"}, item)
check("song_item rounds duration and keeps metadata",
      item == {"file": "a/b/01 Track.mp3", "title": "Song!", "artist": "A",
               "album": "Al", "duration": 123.5}, item)
fallback = mpd.song_item({"file": "x/y/No Title.flac"})
check("song_item falls back to the basename and 0 duration",
      fallback == {"file": "x/y/No Title.flac", "title": "No Title", "artist": "",
                   "album": "", "duration": 0.0}, fallback)
check("song_item reads the Time fallback",
      mpd.song_item({"file": "f", "Time": "42"})["duration"] == 42.0)

# ── A-Z key ──
check("title_key ignores case and punctuation",
      mpd.title_key("The Beatles!") == mpd.title_key("the beatles"))
check("title_key ignores slashes", mpd.title_key("AC/DC") == mpd.title_key("acdc"))
check("library_uri strips the music directory",
      mpd.library_uri("/home/me/Music/a/b.flac", ["/home/me/Music"]) == "a/b.flac" and mpd.library_uri("x/y.mp3", ["/m"]) == "x/y.mp3"
      and mpd.library_uri("/elsewhere/z.mp3", ["/home/me/Music"]) == "/elsewhere/z.mp3")
check("title_key ignores a leading track number",
      mpd.title_key("01. Destroy All") == mpd.title_key("Destroy All") and mpd.title_key("01-02 Backbone") == mpd.title_key("Backbone"))
check("title_key keeps a title that is only a number", mpd.title_key("04") == "04" and mpd.title_key("042104") == "042104")
check("untagged files get a clean title",
      mpd.clean_file_title("x/01 - The_Link.flac") == "The Link" and mpd.clean_file_title("01-02 Backbone.FLAC.1099 kbps.flac") == "Backbone"
      and mpd.clean_file_title("Destroy All [7wNyotJ3T_w].mp3") == "Destroy All")
check("title_key keeps non-latin letters", mpd.title_key("Ärt") == mpd.title_key("ärt"))

# ── sort + page ──
rows = [{"file": "1", "Title": "(Intro)"}, {"file": "2", "Title": "apple"},
        {"file": "3", "Title": "Banana"}, {"file": "4", "Title": "  the  end "}]
page = mpd.songs_page(rows)
check("songs_page sorts A-Z ignoring punctuation",
      [it["title"] for it in page["items"]] == ["apple", "Banana", "(Intro)", "  the  end "],
      page["items"])
check("songs_page reports the full total", page["total"] == 4 and page["offset"] == 0, page)

paged = mpd.songs_page(rows, 1, 2)
check("songs_page honours offset and limit",
      paged["total"] == 4 and paged["offset"] == 1 and [it["title"] for it in paged["items"]] == ["Banana", "(Intro)"],
      paged)
check("songs_page past the end is empty but keeps the total",
      mpd.songs_page(rows, 99, 10)["items"] == [] and mpd.songs_page(rows, 99, 10)["total"] == 4)
many = [{"file": str(i), "Title": "T%03d" % i} for i in range(60)]
check("songs_page defaults to limit 50", len(mpd.songs_page(many)["items"]) == 50)

# ── query ──
query_rows = [{"file": "1", "Title": "Blue Monday", "Artist": "New Order", "Album": "Power"},
              {"file": "2", "Title": "Song", "Artist": "Other", "Album": "Blue"}]
check("query matches title/artist/album case-insensitively",
      mpd.songs_page(query_rows, 0, 50, "BLUE")["total"] == 2)
check("query matches the artist", mpd.songs_page(query_rows, 0, 50, "order")["total"] == 1)
check("query with no match is empty", mpd.songs_page(query_rows, 0, 50, "zzz")["total"] == 0)
check("blank query returns everything", mpd.songs_page(query_rows, 0, 50, "  ")["total"] == 2)

# ── favs ──
fav_rows = [{"file": "a", "Title": "Zed"}, {"file": "b", "Title": "alpha"}]
favs = mpd.favs_items(fav_rows, {"b", "gone/Orphan.mp3"})
check("favs returns only liked files, sorted A-Z",
      [it["title"] for it in favs] == ["alpha", "Orphan"], favs)
check("favs keeps the exact item shape",
      all(set(it) == {"file", "title", "artist", "album", "duration"} for it in favs), favs)
check("favs is empty when nothing is liked", mpd.favs_items(fav_rows, set()) == [])

check("legacy numbered tags split into title and artist",
      mpd.display_tags({"Title": "1038 - Sonne - Caliban"}) == ("Sonne", "Caliban"))
check("existing unrelated artist tags prevent legacy title splitting",
      mpd.display_tags({"Title": "1038 - Sonne - Caliban", "Artist": "Other"}) ==
      ("1038 - Sonne - Caliban", "Other"))


class FixtureMpd:
    def __init__(self):
        self.revision = "1"
        self.scans = 0
        self.art_requests = 0

    def cmd(self, verb, *args):
        if verb == "stats":
            return [("db_update", self.revision), ("songs", "1")]
        if verb == "listallinfo":
            self.scans += 1
            return [("file", "test.flac"), ("Title", "Test")]
        if verb in ("readpicture", "albumart"):
            self.art_requests += 1
            return []
        raise AssertionError(verb)


with tempfile.TemporaryDirectory() as folder:
    mpd.ART_DIR = os.path.join(folder, "art")
    fixture = FixtureMpd()
    initial = mpd.library_rows(fixture)
    check("catalogue cache serves the next page without another complete scan",
          mpd.library_rows(fixture) == initial and fixture.scans == 1)
    fixture.revision = "2"
    check("changing the MPD database revision rebuilds the catalogue",
          mpd.library_rows(fixture) == initial and fixture.scans == 2)
    mpd.art_for(fixture, "test.flac")
    check("a fresh artwork miss suppresses duplicate requests",
          mpd.art_for(fixture, "test.flac") == "" and fixture.art_requests == 2)
    mark = os.path.join(mpd.ART_DIR, os.listdir(mpd.ART_DIR)[0])
    old = time.time() - mpd.ART_MISS_TTL - 60
    os.utime(mark, (old, old))
    check("an expired artwork miss is looked up again",
          mpd.art_for(fixture, "test.flac") == "" and fixture.art_requests == 4)


class FixtureIdle:
    def __init__(self):
        self.s = self
        self.timeout = 10

    def settimeout(self, value):
        self.timeout = value

    def cmd(self, verb, *args):
        if verb != "idle" or self.timeout is not None or "database" not in args:
            raise AssertionError((verb, args, self.timeout))
        return [("changed", "database")]


mpd.Mpd = FixtureIdle
check("idle disables the normal request timeout and subscribes to database changes",
      mpd.run(["idle"]) == {"changed": ["database"]})


class FixtureQueue:
    sent = []
    song = "2"

    def cmd(self, verb, *args):
        if verb == "status":
            return [("state", "play"), ("song", FixtureQueue.song), ("songid", "7")] if FixtureQueue.song else [("state", "stop")]
        if verb == "currentsong":
            return []
        FixtureQueue.sent.append((verb,) + args)
        return []


mpd.Mpd = FixtureQueue
mpd.run(["movenext", "9"]); mpd.run(["movenext", "7"]); mpd.run(["remove", "9"])
FixtureQueue.song = ""
mpd.run(["movenext", "9"])
check("movenext puts a queued song after the current one (first when there is none), never the current one itself; remove takes one song off",
      FixtureQueue.sent == [("moveid", 9, "+0"), ("deleteid", 9), ("moveid", 9, 0)], FixtureQueue.sent)

print("%d failed" % failed if failed else "all cases pass")
sys.exit(1 if failed else 0)
