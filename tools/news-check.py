#!/usr/bin/env python3
# news-check.py — tools/news.py against stand-in sites: reading feeds, finding sources, and telling only what is new. No network.
import importlib.util, json, os, sys, tempfile, time
from email.utils import formatdate

here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("news", os.path.join(here, "news.py"))
N = importlib.util.module_from_spec(spec); spec.loader.exec_module(N)
fails = 0
def check(name, ok, more=""):
    global fails
    fails += not ok
    print(("PASS " if ok else "FAIL ") + name + ("" if ok else "  " + str(more)))

now = time.time()
def rss(title, items):
    return ('<?xml version="1.0"?><rss xmlns:content="http://purl.org/rss/1.0/modules/content/"><channel><title>%s</title>%s</channel></rss>' % (title, "".join(
        '<item><title>%s</title><link>%s</link><guid>%s</guid><pubDate>%s</pubDate><description><![CDATA[%s]]></description>%s</item>' % i for i in items))).encode()
item = lambda n, text="", age=60, more="": ("Story %s &amp; more" % n, "https://site.test/%s" % n, "id-%s" % n, formatdate(now - age), text, more)
def yt(*videos):
    return ('<feed xmlns:yt="y" xmlns:media="m" xmlns="http://www.w3.org/2005/Atom"><title>Tinkerer</title>' + "".join(
        '<entry><id>yt:video:%s</id><title>%s</title><link rel="alternate" href="%s"/><published>%s</published><media:group><media:title>x</media:title><media:description>%s</media:description></media:group></entry>' % v for v in videos) + "</feed>").encode()
iso = time.strftime("%Y-%m-%dT%H:%M:%S+00:00", time.gmtime(now - 600))
UC = "UC" + "a" * 22
VIDEO = ("v1", "A clock made of water", "https://www.youtube.com/watch?v=v1", iso, "SUBSCRIBE for more!\nhttps://shop.test\nToday we build a clock that runs on water. It took nine weeks.")
SHORT = ("v2", "Quick one", "https://www.youtube.com/shorts/v2", iso, "")

pages, asked = {}, []
def get(url, extra=None):
    asked.append((url, extra))
    p = pages.get(url)
    if p is None: raise N.Trouble("It answered with an error (404).")
    if p == 304 or extra and extra.get("If-None-Match") == '"%x"' % (hash(p) & 0xffffffff): return None, {}, url
    return p, {"ETag": '"%x"' % (hash(p) & 0xffffffff)}, url
N.get = get

# ---- pictures for the Front page widget
def pic(more="", text="", base="https://site.test/feed"): return N.read(rss("S", [item(1, text, 60, more)]).replace(b"<rss ", b'<rss xmlns:media="m" ', 1), base)["items"][0]["image"]
check("a story brings its picture, the biggest one named", pic('<media:thumbnail url="https://p.test/s.jpg" width="90"/><media:content url="https://p.test/b.jpg" type="image/jpeg" width="900"/>') == "https://p.test/b.jpg", pic('<media:thumbnail url="https://p.test/s.jpg" width="90"/>'))
check("or the first real one in its words, wherever that is", pic(text='<img src="https://t.test/pixel.gif" width="1"><img width="800" src="/a.jpg?x=1&amp;y=2">') == "https://site.test/a.jpg?x=1&y=2", pic(text='<img width="800" src="/a.jpg">'))
check("a sound is no picture, and nothing unencrypted comes from elsewhere", pic('<enclosure url="https://p.test/a.mp3" type="audio/mpeg"/>') == "" and pic('<media:thumbnail url="http://other.test/s.jpg"/>') == "" and pic('<media:thumbnail url="file:///etc/passwd"/>') == "")
class Sent:
    def __init__(self, b): self.b = b
    def read(self, n): return self.b[:n]
    def __enter__(self): return self
    def __exit__(self, *a): pass
wanted, web_opener = [], N.OPENER
def serve(body):
    class O:
        def open(self, r, timeout=0):
            wanted.append(r.full_url)
            if body is None: raise OSError("gone")
            return Sent(body)
    N.OPENER = O()
with tempfile.TemporaryDirectory() as d:
    N.PICTURES, which, N.shutil.which = d + "/news", N.shutil.which, lambda x: None
    serve(b"\xff\xd8\xff" + b"1" * 50); one = N.picture("https://p.test/b.jpg")["path"]; again = N.picture("https://p.test/b.jpg")["path"]
    check("a picture is fetched once and kept", one and one == again and len(wanted) == 1 and os.path.getsize(one) == 53, (one, wanted))
    serve(b"<html>please log in</html>"); check("a web page is not taken for a picture", N.picture("https://p.test/c.jpg")["path"] == "" and N.picture("https://p.test/c.jpg")["path"] == "" and len(wanted) == 2, wanted)
    serve(b"\x89PNG" + b"0" * 8_000_001); check("nor is one that never ends", N.picture("https://p.test/d.png")["path"] == "")
    serve(None); check("a picture that is gone is no trouble", N.picture("https://p.test/e.png") == {"ok": True, "path": ""})
    N.picture("https://p.test/e.png", now + 2 * 86400); check("what failed is tried again a day later, what came is kept a week", os.path.exists(one) and wanted.count("https://p.test/e.png") == 2, wanted)
    N.picture("https://p.test/e.png", now + 8 * 86400); check("then it goes", not os.path.exists(one))
    N.shutil.which = which
N.OPENER = web_opener

# ---- words
check("the gist skips links, adverts and the title", N.gist("Subscribe at https://x.test\nA clock\nToday we build a clock that runs on water. It took nine weeks.", "A clock") == "Today we build a clock that runs on water. It took nine weeks.")
check("a web page's own line breaks do not end a sentence", N.gist("<p>Many accounts are\nstill stuck.</p>", "T") == "Many accounts are still stuck.", N.gist("<p>Many accounts are\nstill stuck.</p>", "T"))
check("tags, scripts and hidden signs are gone", N.words("<script>bad()</script>a <b>b</b>&amp;c\u202ed", 99) == "a b&c d", repr(N.words("<script>bad()</script>a <b>b</b>&amp;c\u202ed", 99)))
check("a long text is cut", len(N.gist("word " * 900, "T")) < 290)

# ---- reading
f = N.read(rss("Site", [item(1, "<p>Something happened today.</p>")]))
check("RSS", f["items"][0]["title"] == "Story 1 & more" and f["items"][0]["text"] == "Something happened today." and f["items"][0]["url"] == "https://site.test/1" and not f["podcast"], f)
f = N.read(yt(VIDEO, SHORT))
check("YouTube", f["name"] == "Tinkerer" and f["items"][0]["title"] == "A clock made of water" and f["items"][0]["text"].startswith("Today we build") and f["items"][0]["at"] > 0, f)
pod = rss("Pod", [item(1, "About bees.", 60, '<enclosure url="https://cdn.test/1.mp3" type="audio/mpeg"/>')])
check("a podcast is known by its sound", N.read(pod)["podcast"] and N.read(pod)["items"][0]["audio"] == "https://cdn.test/1.mp3")
bad = N.read(rss("S", [("T", "javascript:alert(1)", "g", "nonsense", "", "")]))["items"][0]
check("a link that is not a web address is dropped, and a bad date is no date", bad["url"] == "" and bad["at"] == 0, bad)
check("a page is not a feed", N.read(b"<html><body>hi</body></html>") is None and N.read(b"") is None)
try: N.read(b'<!DOCTYPE x [<!ENTITY a "b">]><rss/>'); check("entities are refused", False)
except N.Trouble: check("entities are refused", True)

big = rss("Old Pod", [item(i) for i in range(1, 9)])
f = N.read(N.first(big[:len(big) * 2 // 3])); check("of a very long feed the first part is read", f and f["name"] == "Old Pod" and 3 < len(f["items"]) < 8, f)

# ---- finding
def said(w):
    try: return N.find(w)
    except N.Trouble as e: return {"ok": False, "error": str(e)}
pages["https://site.test"] = b'<html><head><link rel="alternate" type="application/rss+xml" title="Comments" href="/comments"><link type="application/rss+xml" rel="alternate" href="/news.xml"></head></html>'
pages["https://site.test/news.xml"] = rss("Site | Latest news", [item(1)])
r = said("site.test")
check("a site leads to its feed", r == {"ok": True, "kind": "news", "url": "https://site.test/news.xml", "name": "Site"}, r)
pages["https://bare.test/x"] = b"<html></html>"; pages["https://bare.test/feed"] = rss("Bare: Latest news", [item(1)])
check("a site that does not say where its feed is", said("https://bare.test/x").get("url") == "https://bare.test/feed" and said("https://bare.test/x")["name"] == "Bare")
pages["https://none.test"] = b"<html></html>"
check("a site without one says so", "no news feed" in said("none.test")["error"])
chan = N.YT + "channel_id=" + UC
pages["https://www.youtube.com/@tinkerer"] = ('<link rel="canonical" href="https://www.youtube.com/channel/%s">' % UC).encode(); pages[chan] = yt(VIDEO)
r = said("@tinkerer")
check("a YouTube channel by its @name", r == {"ok": True, "kind": "youtube", "url": chan, "name": "Tinkerer"}, r)
pages["https://itunes.apple.com/search?media=podcast&limit=5&term=bee+hour"] = json.dumps({"results": [{"collectionName": "The Bee Hour", "feedUrl": "https://cdn.test/feed"}]}).encode()
check("a podcast by its name", said("bee hour") == {"ok": True, "kind": "podcast", "url": "https://cdn.test/feed", "name": "The Bee Hour"})
pages["https://l.test/feeds/c/linux_gaming.xml?sort=New"] = rss("Lemmy - linux_gaming", [item(1, 'submitted by <a href="x">ana</a> to <a href="y">linux_gaming</a><br>12 points | <a href="z">3 comments</a><br><a href="q">https://q.test/1</a><p>The new driver finally fixes the stutter.</p>')])
r = said("!linux_gaming@l.test")
check("a group on Lemmy, or its page", r == {"ok": True, "kind": "group", "url": "https://l.test/feeds/c/linux_gaming.xml?sort=New", "name": "linux gaming"} and said("https://l.test/c/linux_gaming") == r and said("https://other.test/c/linux_gaming@l.test?x=1") == r, r)
check("only what the post says is read", N.read(pages[r["url"]])["items"][0]["text"] == "The new driver finally fixes the stutter.", N.read(pages[r["url"]])["items"][0]["text"])
check("Reddit and Spotify say why not", "Reddit" in said("r/linux")["error"] and "Reddit" in said("https://www.reddit.com/r/linux")["error"] and "Spotify" in said("https://open.spotify.com/show/x")["error"])


# ---- people, games, projects
posts = rss("Someone", []).replace(b"</channel>", ("<item><link>https://m.test/1</link><guid>1</guid><pubDate>%s</pubDate><description>&lt;p&gt;My clock runs on water now.&lt;/p&gt;</description></item><item><title>The second clock is a...</title><link>https://m.test/2</link><guid>2</guid><description>The second clock is a disaster, honestly.</description></item>" % formatdate(now)).encode() + b"</channel>")
pages["https://m.test/@ana.rss"] = pages["https://bsky.app/profile/ana.bsky.social/rss"] = posts
r = said("@ana@m.test")
check("somebody on Mastodon", r == {"ok": True, "kind": "social", "url": "https://m.test/@ana.rss", "name": "@ana"} and said("https://m.test/@ana") == r, r)
check("somebody on Bluesky", said("ana.bsky.social") == said("https://bsky.app/profile/ana.bsky.social") and said("ana.bsky.social")["name"] == "@ana", said("ana.bsky.social"))
i = N.read(posts)["items"]
check("a post is told once, not as a title and again", [(x["title"], x["text"]) for x in i] == [("My clock runs on water now.", ""), ("The second clock is a disaster, honestly.", "")], i)
pages["https://medium.test/@bo"] = b'<link rel="alternate" type="application/rss+xml" href="/feed/@bo">'; pages["https://medium.test/feed/@bo"] = rss("Bo", [item(1)])
check("an @page that is not Mastodon is a site", said("https://medium.test/@bo")["url"] == "https://medium.test/feed/@bo")
notes = "We fixed things.<ul class='bb_ul'><li>Bows are <b>faster</b></li><li>The fishing bug is gone<br></li><li>New boat, with sails</ul>"
game = N.STEAM % 42
pages[game] = rss("42", [item(1, notes), item(2, "Half price until Monday, for everyone.")])
r = said("https://store.steampowered.com/app/42/Bee_Game/")
check("a game on Steam", r == {"ok": True, "kind": "game", "url": game, "name": "Bee Game"}, r)
g = N.read(pages[game])["items"]
check("what changed, line by line", g[0]["list"] == ["Bows are faster", "The fishing bug is gone", "New boat, with sails"] and g[1]["list"] == [], g)
check("a sale is not an update", N.counts("game", g[0]) and not N.counts("game", g[1]) and N.counts("news", g[1]) and N.counts("game", {"url": "", "title": "Patch 1.2"}))
check("a plain list of changes too", N.changes("Changes:\n- one thing here\n- another thing\n") == ["one thing here", "another thing"])
pages["https://github.com/a/b/releases.atom"] = rss("Release notes from b", [item(1)])
check("a project on GitHub", said("github.com/a/b") == {"ok": True, "kind": "project", "url": "https://github.com/a/b/releases.atom", "name": "b"}, said("github.com/a/b"))

# ---- what is new
os.environ["XDG_STATE_HOME"] = tempfile.mkdtemp()
src = [{"kind": "news", "url": "https://site.test/news.xml", "name": "Site"}, {"kind": "youtube", "url": chan, "name": "Tinkerer"}, {"kind": "news", "url": "https://gone.test/f", "name": "Gone"}]
r = N.check(src)
check("the first look announces nothing, and has something to read", r["new"] == [] and len(r["latest"]) == 2, r)
check("a source that fails says so and stops nobody", list(r["errors"]) == ["https://gone.test/f"], r["errors"])
check("what was seen is for you only", os.stat(N.store_path()).st_mode & 0o77 == 0)
pages["https://site.test/news.xml"] = rss("Site", [item(3, age=30), item(2, age=9 * 86400), item(1)])
pages[chan] = yt(VIDEO, SHORT)
r = N.check(src)
check("then only what came since: not the old one, not the Short", [i["title"] for i in r["new"]] == ["Story 3 & more"] and r["new"][0]["source"] == "Site" and r["new"][0]["from"] == src[0]["url"], r["new"])
asked.clear(); r = N.check(src)
check("told once", r["new"] == [] and len(r["latest"]) == 4, r)
check("an unchanged feed is not sent again", any(e and e.get("If-None-Match") for _, e in asked))
del pages["https://site.test/news.xml"]; r = N.check(src)
check("a site that is away keeps its place", src[0]["url"] in r["errors"] and len(r["latest"]) == 4)
pages["https://site.test/news.xml"] = rss("Site", [item(4), item(3, age=30), item(1)])
check("and what came meanwhile is told after", [i["title"] for i in N.check(src)["new"]] == ["Story 4 & more"])
del pages[chan]; pages[N.YT + "playlist_id=UU" + "a" * 22] = yt(("v3", "Next", "https://www.youtube.com/watch?v=v3", iso, ""), VIDEO)
check("when YouTube loses the channel's feed, its list of uploads is read", [i["title"] for i in N.check(src)["new"]] == ["Next"])
pk = ["linux 1 -> 2", "mesa 1 -> 2"]
check("updates are told", N.updates(pk, "d1")["tell"] and not N.updates(pk, "d1")["tell"])
check("once a day, and not the same ones the next day", not N.updates(pk + ["zlib 1 -> 2"], "d1")["tell"] and not N.updates(pk, "d2")["tell"] and N.updates(pk + ["zlib 1 -> 2"], "d2")["tell"])
check("no updates, no word", not N.updates([], "d3")["tell"])
check("a look at the news keeps what was told of the updates", N.check(src)["new"] == [] and not N.updates(pk + ["zlib 1 -> 2"], "d4")["tell"])
check("hello, once a day", N.hello("d1")["tell"] and not N.hello("d1")["tell"] and N.hello("d2")["tell"])
band = {"name": "Paper Comets", "wiki": "https://en.wikipedia.org/wiki/x", "story": [["", "Paper Comets are a rock band from Leeds. They were the first band to play on a ferry in the rain."],
    ["History", "The band recorded their first demo in a kitchen because the garage had flooded. Paper Comets nearly broke up when their first drummer died in 1999. It was the first of many records that the band made at home that year.\nPaper Comets were originally named after a biscuit, and only changed it when the bakery wrote to them."]]}
f = N.facts(band)
check("facts are whole sentences that stand alone, and not sad ones", f == ["Paper Comets were originally named after a biscuit, and only changed it when the bakery wrote to them.", "The band recorded their first demo in a kitchen because the garage had flooded."][::1 if f and f[0][0] == "P" else -1], f)
t = 2e9
a = N.fact(band, t)["item"]
check("one of them, then a pause", a and a["text"] == f[0] and a["source"] == "Paper Comets" and N.fact({**band, "name": "The band"}, t + 60)["item"] is None, a)
check("the same band again the next day, with another one, and then no more", N.fact(band, t + 7200)["item"] is None and N.fact(band, t + 90000)["item"]["text"] == f[1] and N.fact(band, t + 190000)["item"] is None)
top = N.TOPIC % "water+clocks"
head = lambda n: ("Clock %d floods kitchen - The Daily Tick" % n, "https://news.google.com/%d" % n, "t%d" % n, formatdate(now - 60 * n), "<a href='x'>Clock floods kitchen</a> The Daily Tick", '<source url="https://tick.test">The Daily Tick</source>')
pages[top] = rss("x", [head(5)])
r = said("# water clocks")
check("a topic", r == {"ok": True, "kind": "topic", "url": top, "name": "water clocks"}, r)
N.check([r]); pages[top] = rss("x", [head(3), head(2), head(5)])
n = N.check([r])["new"]
check("the newest headline of a topic, and who has it", [(i["title"], i["text"]) for i in n] == [("Clock 2 floods kitchen", "Reported by The Daily Tick.")], n)
pages[N.TRIVIA] = json.dumps({"parse": {"text": "<ul><li>... that a man was <b>killed</b> by a very large clock in 1850?</li><li>... that <b><a href=\"/wiki/Water_clock\">the water clock</a></b> <i>(pictured)</i> once started every trial in Athens?</li><li>Archive</li></ul>"}}).encode()
i = N.trivia(t)["item"]
check("a fact, whole and not sad", i and i["text"] == "that the water clock once started every trial in Athens?" and i["url"] == "https://en.wikipedia.org/wiki/Water_clock", i)
check("not again, and not in a row", N.trivia(t + 60)["item"] is None and N.trivia(t + 90000)["item"] is None)
# ---- catch me up
with open(N.store_path(), "w") as f: f.write("{}")
pages[src[0]["url"]] = rss("Site", [item(1)]); N.check(src[:1]); pages[src[0]["url"]] = rss("Site", [item(3), item(2), item(1)])
N.check(src[:1]); m = N.missed()["items"]
check("what came is missed until it is heard", len(m) == 2 and [i["title"] for i in N.missed([m[0]["id"]])["items"]] == [m[1]["title"]], m)
N.check(src[:1]); check("and it is not missed again", len(N.missed()["items"]) == 1)
check("for three days", N.missed((), time.time() + 5 * 86400)["items"] == [])
pages[src[0]["url"]] = rss("Site", [item(4)]); N.check(src[:1]); N.check([]); check("a source that is gone takes its things with it", N.missed()["items"] == [])

# ---- the radio's show reads what is there, also what is old
pages[src[0]["url"]] = rss("Site", [item(4), item(3)]); N.check(src[:1])
with open(N.store_path()) as f: show = json.load(f)["show"]["items"]
check("the radio finds the latest, with its source", len(show) == 2 and show[0]["source"] == src[0]["name"] and "more" in show[0], show)
long = " ".join("Sentence number %d says something of its own." % n for n in range(60))
check("and more of a long story", 900 < len(N.gist(long, "x", 900, 1000)) <= 1000 and len(N.gist(long, "x")) <= 280)

# ---- a list made anew each day, without dates
day = lambda *n: rss("Trending", [("Repo %d" % i, "https://site.test/r%d" % i, "r%d" % i, "", "A useful thing, number %d." % i, "") for i in n])
hot = [{"kind": "news", "url": "https://hot.test/f", "name": "Trending"}]
pages[hot[0]["url"]] = day(1, 2, 3); N.check(hot); pages[hot[0]["url"]] = day(4, 2, 5, 6, 7)
n = N.check(hot)["new"]; check("only its first two new ones", [i["title"] for i in n] == ["Repo 4", "Repo 5"], n)
check("and the others are not brought up later", N.check(hot)["new"] == [])

# ---- a line is spoken sentence by sentence, so that the first is heard at once
sp = importlib.util.spec_from_file_location("say", os.path.join(here, "news-say.py")); S = importlib.util.module_from_spec(sp); sp.loader.exec_module(S)
cut = lambda l: S.pieces(l)
check("sentences", cut("Next, from BBC. Dr. Ana Bee of the U.S. says version 1.4 works. Nobody else has tried it yet!") == ["Next, from BBC.", "Dr. Ana Bee of the U.S. says version 1.4 works.", "Nobody else has tried it yet!"], cut("Next, from BBC. Dr. Ana Bee of the U.S. says version 1.4 works. Nobody else has tried it yet!"))
run = "it goes on and on, " * 20
check("a long one is cut at a comma, and no word is lost", all(len(p) <= 170 for p in cut(run)) and " ".join(cut(run)) == run.strip(), cut(run))
check("nothing is nothing", cut("  ") == [] and cut("x" * 400) == ["x" * 400])

# ---- what the pop-up gets of a sentence: words in order inside the sound, and each sentence at its own pace
try:
    import numpy as np
except ImportError:
    print("SKIP loudness of the voice (numpy)")
else:
    sr = 24000; t = np.arange(sr * 2) / sr; x = np.where((t > 0.2) & (t < 0.9) | (t > 1.2) & (t < 1.8), 0.5 * np.sin(2 * np.pi * 300 * t), 0)
    b, w, secs = S.heard(x, sr, "One two, three four.".split())
    check("loudness 50 times a second in nine parts", len(b) == 9 * 100 and set(b[:9]) == {"0"} and max(b) == "o" and secs == 2, (len(b), secs))
    check("the words follow the pause", [i[1] for i in w] == ["One", "two,", "three", "four."] and 0.1 < w[0][0] < 0.3 and w[1][0] < 0.9 and 1.1 < w[2][0] < 1.3, w)
    check("silence has no words", S.heard(np.zeros(sr), sr, ["a"])[1] == [])
p = [S.pace(l, 1, False) for l in ("Huh.", "A much longer sentence that goes on for quite a while and then some more until it is over.", "Did you know that?")]
check("a remark takes its time", p[0][0] < p[1][0] and p[0][2] > p[1][2] and p[2][2] > p[1][2] and all(0.8 < i[0] < 1.1 for i in p), p)

# ---- the website that is open
import sqlite3
sp = importlib.util.spec_from_file_location("site", os.path.join(here, "news-site.py")); W = importlib.util.module_from_spec(sp); sp.loader.exec_module(W); W.N = N
W.HOME = tempfile.mkdtemp(); os.makedirs(W.HOME + "/.zen/p"); os.makedirs(W.HOME + "/.config/chromium/Default")
def went(url, ago, fox=True):
    db = sqlite3.connect(W.HOME + ("/.zen/p/places.sqlite" if fox else "/.config/chromium/Default/History"))
    db.execute("CREATE TABLE IF NOT EXISTS %s" % ("moz_places (url, last_visit_date)" if fox else "urls (url, last_visit_time)"))
    db.execute("INSERT INTO %s VALUES (?, ?)" % ("moz_places" if fox else "urls"), (url, int((time.time() - ago + (0 if fox else 11644473600)) * 1e6))); db.commit(); db.close()
went("https://www.hivehub.com/secret/page?q=me", 60); went("https://old.test.com/", 90, False)
check("the page opened last, in any browser", W.visited(time.time()) == "https://www.hivehub.com/secret/page?q=me" and W.visited(time.time() + 170) == "")
check("a site by its name", W.site("https://gist.github.com/x") == ("github.com", "github") and W.site("https://www.bbc.co.uk/news") == ("bbc.co.uk", "bbc"))
check("what is private is not looked up", not any(W.site(u) for u in ("http://localhost:3000", "http://192.168.1.4/", "https://mybank.com", "https://mail.proton.me", "https://nas.lan", "file:///etc/passwd", "about:blank", "")))
real, sent = N.get, []
def wiki(link): N.get = lambda u, e=None: (sent.append(u), (json.dumps({"query": {"pages": [{"title": "HiveHub (website)", "fullurl": "https://en.wikipedia.org/wiki/HiveHub", "extlinks": [{"url": link}], "extract": "HiveHub is a site.\n== History ==\nHiveHub was founded in a garage by two beekeepers who had lost their only spreadsheet."}]}}).encode(), {}, u))[1]
wiki("https://other.test/"); r = W.look()["item"]
check("an article that does not link to the site is not about it", r is None and len(sent) == 2, r)
check("only the site's name is sent", not any("secret" in u or "q%3Dme" in u for u in sent), sent)
with open(N.store_path(), "w") as f: f.write("{}")
wiki("https://hivehub.com/"); r = W.look()["item"]
check("the story of the site", r and r["source"] == "HiveHub" and r["text"].startswith("HiveHub was founded in a garage"), r)
check("once a week", W.look()["item"] is None)
N.get = real
with open(N.store_path(), "w") as f: f.write("{broken")
check("a broken memory starts over, quietly", N.check(src)["new"] == [])
print("%d FAILED" % fails if fails else "all cases pass")
sys.exit(1 if fails else 0)
