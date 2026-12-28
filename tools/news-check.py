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
check("Reddit and Spotify say why not", "Reddit" in said("r/linux")["error"] and "Reddit" in said("https://www.reddit.com/r/linux")["error"] and "Spotify" in said("https://open.spotify.com/show/x")["error"])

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
with open(N.store_path(), "w") as f: f.write("{broken")
check("a broken memory starts over, quietly", N.check(src)["new"] == [])
print("%d FAILED" % fails if fails else "all cases pass")
sys.exit(1 if fails else 0)
