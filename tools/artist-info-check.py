#!/usr/bin/env python3
"""artist-info-check.py — what tools/artist-info.py reads out of an article and a MusicBrainz entry (no network)."""
import importlib.util, os
here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("artist_info", os.path.join(here, "artist-info.py"))
A = importlib.util.module_from_spec(spec); spec.loader.exec_module(A)

text = "Paper Comets are a band.\nThey play.\n\n\n== History ==\n\n\n=== Early years ===\nTapes  first.\n\n== Discography ==\nLoose Orbit\n=== Singles ===\nTail\n== Style ==\nLoud.\n== References ==\n"
assert A.sections(text) == [["", "Paper Comets are a band.\nThey play."], ["Early years", "Tapes first."], ["Style", "Loud."]]
assert A.sections(None) == [] and A.sections("") == []
assert A.sections("a\n== B ==\n" + "x" * 30, limit=20) == [["", "a"]]

rel = lambda n, attrs, begin=None, end=None, ended=False, **k: dict({"type": "member of band", "direction": "backward", "artist": {"id": n, "name": n}, "attributes": attrs, "begin": begin, "end": end, "ended": ended}, **k)
got = A.members([rel("Rui", ["bass guitar"], "2014-02", "2016", True), rel("Ines", ["original", "lead vocals"], "2014"), rel("Ines", ["guitar"], "2018"),
                 rel("Back", ["drums"], "2010", "2012", True), rel("Back", ["drums"], "2020"), rel("X", [], direction="forward"), rel("Y", [], type="collaboration")])
assert [m["name"] for m in got] == ["Back", "Ines", "Rui"], got
assert got[0]["begin"] == "2010" and got[0]["end"] == "" and got[0]["ended"] is False and got[0]["does"] == ["drums"]
assert got[1]["does"] == ["lead vocals", "guitar"] and got[2] == {"name": "Rui", "does": ["bass guitar"], "begin": "2014", "end": "2016", "ended": True}
assert A.members(None) == []
assert A.origin({"begin-area": {"name": "Porto"}, "area": {"name": "Portugal"}}) == "Porto, Portugal" and A.origin({"area": {"name": "Portugal"}, "begin-area": None}) == "Portugal" and A.origin({}) == ""

# MusicBrainz says "busy" now and then: it is asked again; anything else is a failure at once
import urllib.error
naps, calls, answers = [], [], []
A.time = type("T", (), {"sleep": staticmethod(naps.append), "time": staticmethod(lambda: 0.0)})
def fake(url):
    calls.append(url)
    code = answers.pop(0) if answers else 200
    if code != 200:
        raise urllib.error.HTTPError(url, code, "no", {"Retry-After": "1"}, None)
    return {"ok": True}
A.get = fake
answers[:] = [503, 503, 429]
assert A.mb("artist/") == {"ok": True} and len(calls) == 4 and sum(naps) >= 3
for codes, asked in (([404], 1), ([503] * 50, 7)):
    calls.clear(); answers[:] = codes
    try:
        A.mb("artist/"); assert False, "a failure must be told"
    except urllib.error.HTTPError as e:
        assert e.code == codes[0] and len(calls) == asked, (codes[0], len(calls))
print("artist-info-check: OK")
