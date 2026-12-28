#!/usr/bin/env python3
# Chameleon · tools/news.py — what is new from the sources you chose (services/NewsService.qml). RSS and Atom, no account, no key.
#   news.py find <words>   a site, a feed, a YouTube channel (@name or its address), a podcast (its name or Apple link),
#                          a person on Mastodon (@name@server) or Bluesky, a game on Steam or a project on GitHub (their addresses), or a # topic
#                          -> {"ok":true,"kind":"news|youtube|podcast|social|game|project|topic|group","url":<feed>,"name":…} or {"ok":false,"error":<for people>}
#   news.py check          the sources as JSON on stdin [{kind,url,name}] -> {"ok":true,"new":[…],"latest":[…],"errors":{url:words}}
#   news.py updates        the waiting system updates as JSON lines on stdin -> {"ok":true,"tell":bool}: once a day at most, never twice
#   news.py missed         the ids that were heard on stdin -> {"ok":true,"items":what came in the last days and nobody heard}
#   news.py hello          -> {"ok":true,"tell":bool}: the first time today?
#   news.py trivia         -> {"ok":true,"item":one of Wikipedia's "Did you know" facts, every few hours, or null}
#   news.py picture <url>  a story's picture for the Front page widget -> {"ok":true,"path":<file, or "">}, kept for a week
#   news.py fact           what tools/artist-info.py says about a band on stdin -> {"ok":true,"item":one thing about it, or null}
# A source seen for the first time announces nothing: only what comes after it is news. What was seen is kept in
# $XDG_STATE_HOME/chameleon/news.json, readable by you only, because a private podcast feed has its key in the address.
import concurrent.futures, contextlib, email.utils, fcntl, hashlib, html, http.client, json, os, re, shutil, subprocess, sys, time, urllib.error, urllib.parse, urllib.request
import datetime
import xml.etree.ElementTree as ET

UA = "Mozilla/5.0 (compatible; chameleon-shell-news)"
MOST = 3_000_000            # bytes of one answer; of a longer feed (a podcast of ten years) only the first, newest part is read
FRESH = 3 * 86400           # older than this is not news, whatever the feed says
KEPT, SEEN = 5, 400         # items kept to read again, ids remembered, for each source
YT = "https://www.youtube.com/feeds/videos.xml?"


class Trouble(Exception):
    """Words for people."""


def web(url):
    return url if re.match(r"https?://[^/\s]", str(url or ""), re.I) else ""


class OnlyWeb(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not web(newurl):
            raise Trouble("That address leads somewhere that is not a web page.")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


OPENER = urllib.request.build_opener(OnlyWeb)


def first(body):
    for end, shut in ((b"</item>", b"</channel></rss>"), (b"</entry>", b"</feed>")):
        at = body.rfind(end)
        if at > 0:
            return body[:at + len(end)] + shut
    raise Trouble("Its feed is too big to read.")


def get(url, extra=None):
    """(body, headers, final address), or (None, headers, url) when nothing changed since last time."""
    if not web(url):
        raise Trouble("That is not a web address.")
    head = {"User-Agent": UA, "Accept": "application/rss+xml, application/atom+xml, application/xml;q=0.9, text/html;q=0.8, */*;q=0.5"}
    if re.match(r"https://(www\.)?youtube\.com/", url, re.I):
        head["Cookie"] = "SOCS=CAI"        # "reject all": without an answer Europe gets the cookie question in place of the page
    head.update(extra or {})
    try:
        with OPENER.open(urllib.request.Request(urllib.parse.quote(url, safe="%/:=&?~#+!$,;'@()*[]"), headers=head), timeout=15) as r:
            body = r.read(MOST + 1)
            if len(body) > MOST:
                body = first(body)
            return body, r.headers, r.geturl()
    except urllib.error.HTTPError as e:
        if e.code == 304:
            return None, e.headers, url
        raise Trouble("It answered with an error (%d)." % e.code)
    except (OSError, ValueError, http.client.HTTPException):
        raise Trouble("It could not be reached.")


# ---- reading a feed
def tag(e):
    return e.tag.rsplit("}", 1)[-1].lower() if isinstance(e.tag, str) else ""


def kid(e, *names):
    for n in names:
        for c in e:
            if tag(c) == n and ((c.text or "").strip() or len(c)):
                return c
    return None


def words(s, most):
    s = str(s or "")
    if re.search(r"<(p|br|div|li)\b", s, re.I):      # in a web page a line break in the source is only a space
        s = re.sub(r"\s+", " ", s)
    s = html.unescape(re.sub(r"<(script|style)\b.*?</\1>", " ", s, flags=re.S | re.I))
    s = re.sub(r"</?(p|br|li|div|h\d|ul|tr)\b[^>]*>", "\n", s, flags=re.I)
    s = html.unescape(re.sub(r"<[^>]*>", "", s))
    s = "\n".join(" ".join(l.split()) for l in re.sub(r"[\x00-\x09\x0b-\x1f\x7f\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]", " ", s).split("\n"))
    return s.strip()[:most]


def text(e, most=300):
    return words("".join(e.itertext()), most).replace("\n", " ") if e is not None else ""


PROMO = re.compile(r"https?:|www\.|subscribe|sponsor|patreon|discount|promo code|follow (me|us)|sign up|newsletter|\bmerch\b|affiliate|#\w|\.com\b|adchoices|learn more about your ad", re.I)


def gist(raw, title, enough=170, most=280):
    """The first sentences that say something: no links, no adverts, not the title again."""
    out, had = "", re.sub(r"\W+", "", title).lower()
    for line in words(raw, 6000).split("\n"):
        for s in re.split(r"(?<=[.!?])\s+(?=[\"'“‘(]?[A-Z0-9])", line):
            s = re.sub(r"\s*(\[?(…|\.\.\.)\]?|(continue reading|read more|read the full).*)$", "", s, flags=re.I).strip()
            bare = re.sub(r"\W+", "", s).lower()
            if len(bare) < 12 or s[-1] == ":" or bare in had or had and bare.startswith(had) and len(bare) < len(had) + 12 or PROMO.search(s) or re.match(r"(the post .+ (appeared first|first appeared)|# ?comments:|article url|comments url|points:|submitted by|\d+ points? \|)", s, re.I):
                continue
            if len(out) + len(s) > most:
                if out:
                    return out
                s = s[:260].rsplit(" ", 1)[0].rstrip(",;:") + "…"
            out = (out + " " + s).strip()
            if s[-1] not in ".!?…\"”":
                out += "."
            if len(out) > enough:
                return out
    return out


def changes(raw):
    """What a list of changes says, one line each: [] when it is not one."""
    s = html.unescape(str(raw or ""))
    got = re.findall(r"<li\b[^>]*>(.*?)(?=<li\b|</li>|</[uo]l>)", s, re.S | re.I) or re.findall(r"^\s*(?:[-*•–]|\[\*\])\s+(.+)$", words(s, 20000), re.M)
    out = []
    for g in got:
        t = words(g, 200).replace("\n", " ").strip()
        if len(t) > 5 and t not in out:
            out.append(t if len(t) <= 160 else t[:158].rsplit(" ", 1)[0].rstrip(",;:") + "…")
    return out[:40]


STEAM = "https://store.steampowered.com/feeds/news/app/%s/?l=english"
UPDATE = re.compile(r"\b(updates?|updated|patch(es)?|hot ?fix(es)?|changelog|release notes|version|build)\b|\bv?\d+\.\d+", re.I)


def counts(kind, i):
    """Is it news of this kind of source? A Short is not, and neither is a sale of a game: only what changed in it."""
    return "/shorts/" not in i["url"] and (kind != "game" or len(i.get("list") or []) > 2 or bool(UPDATE.search(i["title"])))


def when(e):
    t = text(kid(e, "pubdate", "published", "date", "updated"), 80)
    if not t:
        return 0
    try:
        return int(email.utils.parsedate_to_datetime(t).timestamp())
    except (ValueError, TypeError, IndexError, OverflowError):
        pass
    try:
        d = datetime.datetime.fromisoformat(t.replace("Z", "+00:00"))
        return int((d if d.tzinfo else d.replace(tzinfo=datetime.timezone.utc)).timestamp())
    except (ValueError, OverflowError):
        return 0


def tree(body):
    if re.search(rb"<!ENTITY", body[:20000], re.I):
        raise Trouble("Its feed is not one this can read.")
    try:
        root = ET.fromstring(body.lstrip())
    except (ET.ParseError, ValueError, LookupError):
        return None
    return root if tag(root) in ("rss", "feed", "rdf") else None


def picture_in(e, link, base):
    """The address of a story's own picture: named by the feed, or the first one in its words. Only encrypted, or from the feed's own site."""
    named, said = [], []
    for c in e.iter():
        t, url = tag(c), c.get("url") or ""
        kind = str(c.get("type") or c.get("medium") or "")
        if t == "thumbnail" and url or t in ("content", "enclosure") and url and (kind.startswith("image") or not kind and re.search(r"\.(jpe?g|png|webp)(\?|$)", url, re.I)):
            named.append((int(c.get("width")) if str(c.get("width")).isdigit() else 0, url))
        elif t == "link" and c.get("rel") == "enclosure" and str(c.get("type")).startswith("image"):
            named.append((0, c.get("href") or ""))
        elif t == "image" and c.get("href"):
            said.append(c.get("href"))
        elif t in ("description", "encoded", "content", "summary"):
            for img in re.findall(r"<img\b[^>]*>", "".join(c.itertext())[:60000], re.I)[:6]:
                src = re.search(r"""\bsrc\s*=\s*["']?([^"'\s>]+)""", img, re.I)
                if src and not re.search(r"""\b(width|height)\s*=\s*["']?\d\d?\b(?!\d)|avatar|emoji|badge|pixel|feedburner|\.svg|\.gif\b""", img, re.I):
                    said.append(html.unescape(src[1]))
    own = urllib.parse.urlsplit(base)[:2]
    for url in [u for _, u in sorted(named, key=lambda n: -n[0])] + said:
        url = urllib.parse.urljoin(link or base, url.strip())
        if web(url) and len(url) < 2000 and (url.lower().startswith("https://") or urllib.parse.urlsplit(url)[:2] == own):
            return url
    return ""


def read(body, base=""):
    """{"name", "podcast", "items": [newest first as the feed has them]} or None: not a feed"""
    root = tree(body)
    if root is None:
        return None
    top = kid(root, "channel") if tag(root) != "feed" else root
    top = root if top is None else top
    items = []
    for e in root.iter():
        if tag(e) not in ("item", "entry"):
            continue
        link = audio = ""
        for c in e.iter():
            t = tag(c)
            if t == "link":
                href = (c.get("href") or c.text or "").strip()
                if c.get("rel") == "enclosure":
                    if str(c.get("type")).startswith("audio"): audio = audio or web(href)
                elif not link and c.get("rel", "alternate") == "alternate" and href:
                    link = web(urllib.parse.urljoin(base, href))
            elif t == "enclosure" and str(c.get("type")).startswith("audio"):
                audio = audio or web(c.get("url"))
        title = text(kid(e, "title"))
        group = kid(e, "group")
        about = kid(e, "description", "summary", "encoded", "content")
        if about is None and group is not None:
            about = kid(group, "description")
        g = kid(e, "guid", "id", "videoid")
        own = text(g, 500) or link or title
        # a post has no title, or its own first words with dots: what it says is all there is
        cut = re.fullmatch(r"(.{8,}?)\s*(?:…|\.\.\.)", title)
        bare = about is not None and (not title or bool(cut) and text(about, 1000).startswith(cut[1]))
        if bare:
            title = text(about, 1000)
            title = title if len(title) <= 240 else title[:238].rsplit(" ", 1)[0].rstrip(",;:") + "…"
        if not title or not own:
            continue
        by = text(kid(e, "source"), 80)           # a search for a topic: the headline, and which site has it
        if by and title.endswith(" - " + by):
            title, about = title[:-len(by) - 3].strip(), None
        raw = "\n".join(about.itertext()) if about is not None else ""
        items.append({"id": hashlib.sha1(own.encode()).hexdigest()[:16], "title": title, "text": "Reported by %s." % by if by and about is None else "" if bare else gist(raw, title), "more": "" if bare else gist(raw, title, 900, 1000), "list": changes(raw), "url": link or audio, "audio": audio, "image": picture_in(e, link, base), "at": when(e)})
        if len(items) >= 60:
            break
    return {"name": text(kid(top, "title"), 60), "podcast": sum(1 for i in items if i["audio"]) * 2 > len(items), "items": items}


# ---- finding a source from what a person types
def channel(address):
    m = re.search(r"/channel/(UC[\w-]{22})", address)
    if m:
        return m[1]
    page = (get(address)[0] or b"").decode("utf-8", "replace")
    m = re.search(r'(?:channel_id=|"externalId":"|"channelId":"|youtube\.com/channel/)(UC[\w-]{22})', page)
    if not m:
        raise Trouble("No YouTube channel was found there.")
    return m[1]


def podcast(url):
    try:
        found = json.loads(get(url)[0] or b"{}").get("results") or []
    except ValueError:
        found = []
    hit = next((r for r in found if web(r.get("feedUrl"))), None)
    if not hit:
        raise Trouble("No podcast by that name was found. For a website, paste its address.")
    return {"ok": True, "kind": "podcast", "url": hit["feedUrl"], "name": words(hit.get("collectionName"), 60).replace("\n", " ") or "Podcast"}


def follow(kind, url, name):
    feed = feed_at(url)             # says so when nobody is there
    return {"ok": True, "kind": kind, "url": url, "name": words(name, 60)}


TOPIC = "https://news.google.com/rss/search?q=%s+when:2d&hl=en-US&gl=US&ceid=US:en"


def find(said):
    said = said.strip()[:500]
    if re.fullmatch(r"#\s*\S.*", said):
        topic = said[1:].strip()[:80]
        return follow("topic", TOPIC % urllib.parse.quote_plus(topic), topic)
    if not said:
        raise Trouble("Type a site, a YouTube channel or a podcast.")
    m = re.fullmatch(r"@([\w.-]+)@([\w-]+(\.[\w-]+)+)", said) or re.fullmatch(r"https?://([\w-]+(?:\.[\w-]+)+)/@([\w.-]+)/?", said, re.I)
    if m and "youtube.com" not in said.lower():     # @name@server, or its page: Mastodon and what speaks like it
        name, server = (m[1], m[2]) if said[0] == "@" else (m[2], m[1])
        try:
            return follow("social", "https://%s/@%s.rss" % (server, name), "@" + name)
        except Trouble:
            if said[0] == "@":
                raise
    m = re.fullmatch(r"!([\w-]+)@([\w-]+(?:\.[\w-]+)+)", said) or re.match(r"https?://([\w-]+(?:\.[\w-]+)+)/c/([\w-]+)(?:@([\w.-]+))?(?:[/?].*)?$", said, re.I)
    if m and "youtube.com" not in said.lower():     # !name@server, or its page: a community on Lemmy, asked of the server it lives on
        name, server = (m[1], m[2]) if said[0] == "!" else (m[2], m[3] or m[1])
        return follow("group", "https://%s/feeds/c/%s.xml?sort=New" % (server, name), name.replace("_", " "))
    m = re.fullmatch(r"@?([\w-]+\.bsky\.social)", said, re.I) or re.match(r"(?:https?://)?bsky\.app/profile/([\w.:-]+)", said, re.I)
    if m:
        return follow("social", "https://bsky.app/profile/%s/rss" % m[1], "@" + m[1].replace(".bsky.social", ""))
    m = re.match(r"(?:https?://)?store\.steampowered\.com/(?:news/)?app/(\d+)(?:/([\w-]+))?", said, re.I)
    if m:
        return follow("game", STEAM % m[1], (m[2] or "").replace("_", " ").strip() or "Steam game " + m[1])
    m = re.match(r"(?:https?://)?(?:www\.)?github\.com/([\w-]+)/([\w.-]+)", said, re.I)
    if m:
        return follow("project", "https://github.com/%s/%s/releases.atom" % (m[1], m[2]), m[2])
    if re.match(r"(https?://)?((www|old|new|m)\.)?(reddit\.com|redd\.it)\b|/?r/\w+/?$", said, re.I):
        raise Trouble("Reddit closed its feeds in November 2026, so subreddits cannot be followed. Lemmy has groups like them: try !linux_gaming@lemmy.world.")
    if re.match(r"(https?://)?(open\.)?spotify\.com\b|spotify:", said, re.I):
        raise Trouble("Spotify does not share its podcasts. Type the podcast's name and it is found in the open directory.")
    if re.fullmatch(r"@[\w.\-·]+", said):
        said = "https://www.youtube.com/" + said
    elif not web(said) and re.fullmatch(r"[^\s/@]+\.[a-z]{2,}(/\S*)?", said, re.I):
        said = "https://" + said
    if not web(said):
        return podcast("https://itunes.apple.com/search?" + urllib.parse.urlencode({"media": "podcast", "limit": 5, "term": said}))
    host = (urllib.parse.urlsplit(said).hostname or "").lower()
    if re.search(r"(^|\.)youtube\.com$", host) and "/feeds/" not in said:
        url = YT + "channel_id=" + channel(re.sub(r"^http:", "https:", said))
        feed = feed_at(url)
        return {"ok": True, "kind": "youtube", "url": url, "name": feed["name"] or "YouTube"}
    m = re.search(r"/id(\d+)", said) if host == "podcasts.apple.com" else None
    if m:
        return podcast("https://itunes.apple.com/lookup?entity=podcast&id=" + m[1])
    body, _, at = get(said)
    feed, url = read(body or b"", at), at
    if not feed:
        page = (body or b"").decode("utf-8", "replace")
        tries = [t for t in re.findall(r"<link\b[^>]*>", page, re.I) if re.search(r"application/(rss|atom)\+xml", t, re.I) and not re.search(r"comments", t, re.I)]
        tries = [html.unescape(m[1]) for m in (re.search(r"""href\s*=\s*["']?([^"'\s>]+)""", t, re.I) for t in tries) if m][:3] + ["/feed", "/rss.xml", "/feed.xml", "/rss"]
        for t in tries:
            url = urllib.parse.urljoin(at, t)
            try:
                b, _, url = get(url)
                feed = read(b or b"", url)
            except Trouble:
                continue
            if feed and feed["items"]:
                break
        else:
            raise Trouble("This site has no news feed.")
    kind = "youtube" if "youtube.com/feeds/" in url else "podcast" if feed["podcast"] else "news"
    return {"ok": True, "kind": kind, "url": url, "name": re.split(r"\s+[|»–—-]\s+|:\s+(?=(?:recent|latest|all|top|new|news|rss|feed)\b)", feed["name"], flags=re.I)[0].strip() or host}


def feed_at(url, extra=None):
    """A feed from its address. YouTube loses channel feeds for hours at a time; the channel's list of uploads has the same videos."""
    m = re.search(r"channel_id=UC([\w-]{22})", url)
    try:
        body, head, at = get(url, extra)
    except Trouble:
        if not m:
            raise
        body, head, at = get(YT + "playlist_id=UU" + m[1])
    if body is None:
        return None
    feed = read(body, at)
    if not feed:
        raise Trouble("It no longer has a news feed there.")
    feed["head"] = {k: v for k, v in (("etag", head.get("ETag")), ("modified", head.get("Last-Modified"))) if v and at == url}
    return feed


# ---- what is new
def store_path():
    return os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "chameleon", "news.json")


@contextlib.contextmanager
def memory():
    """What was told before: {"feeds": {}, "updates": {}, "hello": {}, "facts": {}, "trivia": {}, "sites": {}, "missed": {}, "show": {}}. Changes to it are kept."""
    path = store_path()
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path + ".lock", "w") as lock:         # a second copy of the shell must not announce the same things
        fcntl.flock(lock, fcntl.LOCK_EX)
        try:
            with open(path) as f:
                was = json.load(f)
        except (OSError, ValueError):
            was = {}
        kept = {k: was[k] if isinstance(was, dict) and isinstance(was.get(k), dict) else {} for k in ("feeds", "updates", "hello", "facts", "trivia", "sites", "missed", "show")}
        yield kept
        fd = os.open(path + ".tmp", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w") as f:
            json.dump(kept, f)
        os.replace(path + ".tmp", path)


def updates(waiting, today=None):
    """Are these waiting updates worth a word? Once a day at most, and only when there is one that was not told."""
    today, lines = today or time.strftime("%Y-%m-%d"), [str(l)[:200] for l in waiting][:2000]
    with memory() as kept:
        was = kept["updates"]
        tell = bool(set(lines) - set(was.get("told") or [])) and was.get("day") != today
        if tell:
            kept["updates"] = {"day": today, "told": lines}
    return {"ok": True, "tell": tell}


def hello(today=None):
    """The first time today?"""
    today = today or time.strftime("%Y-%m-%d")
    with memory() as kept:
        first = kept["hello"].get("day") != today
        kept["hello"] = {"day": today}
    return {"ok": True, "tell": first}


GAP = 45 * 60               # seconds between two facts, whoever plays
FUN = re.compile(r"\b(first|only|record|founded|started|launched|began|number one|no\. 1|originally|named after|name (came|comes)|refused|accident\w*|banned|million|youngest|inspired|nearly|almost|sued|fired|secret\w*|despite|because|instead|garage|school|demo|bet|joke|dream|mistake|lost|broke|won|guinness|kitchen|bathroom|basement)\b", re.I)
SAD = re.compile(r"\b(died|dies|death|dead|suicide|kill\w*|murder\w*|abuse\w*|assault\w*|rape\w*|overdos\w*|cancer|crash\w*|lawsuit|alleg\w*|arrest\w*|convicted|addict\w*|heroin|cocaine|funeral)\b", re.I)


def facts(who):
    """Whole sentences of the article about a band that make sense on their own, the best first. Nothing is reworded."""
    name, out = str(who.get("name") or ""), []
    self_said = re.compile(r"\b(%s|the (band|group|duo|trio|singer|rapper|producer|musician|site|website|company|service|project))\b" % re.escape(name), re.I)
    for n, part in enumerate((who.get("story") or [])[:20]):
        text_ = words(part[1] if isinstance(part, list) and len(part) == 2 else "", 24000)
        for s in re.split(r"(?<=[a-z0-9\"”)][.!?])\s+(?=[\"“A-Z0-9])", text_.replace("\n", " \n ")):
            s = " ".join(s.split())
            if not 50 <= len(s) <= 230 or s[-1] not in ".!?" or not name or not self_said.search(s[:90]) or SAD.search(s) or s.count("(") != s.count(")") or s.count('"') % 2:
                continue
            if re.match(r"(he|she|it|they|this|these|those|that|his|her|their|its|however|also|but|and|then|later|there|another|both|such|as a result|in addition|after this|following (this|that))\b", s, re.I):
                continue
            fun = len(set(m[0].lower() for m in FUN.finditer(s)))
            if fun:
                out.append((-fun, n, s))
    return [s for _, _, s in sorted(out, key=lambda x: x[:2])]


def fact(who, now=None):
    """One thing about the band that plays that was not told before, or nothing: once a day for each band, and never in a row."""
    now, name = now or time.time(), str(who.get("name") or "")
    with memory() as kept:
        was = kept["facts"]
        bands, told = was.get("bands") or {}, was.get("told") or []
        if now - (was.get("at") or 0) < GAP or now - bands.get(name.lower(), 0) < 86400:
            return {"ok": True, "item": None}
        key = lambda s: hashlib.sha1(s.encode()).hexdigest()[:12]
        s = next((s for s in facts(who) if key(s) not in told), None)
        if not s:
            return {"ok": True, "item": None}
        bands = {k: v for k, v in bands.items() if now - v < 86400}
        kept["facts"] = {"at": now, "bands": {**bands, name.lower(): now}, "told": (told + [key(s)])[-1000:]}
    return {"ok": True, "item": {"id": key(s), "kind": "music", "from": "music", "source": words(name, 60), "title": "Did you know?", "text": s, "url": web(who.get("wiki")), "audio": "", "list": []}}


TRIVIA = "https://en.wikipedia.org/w/api.php?action=parse&page=Template:Did_you_know&prop=text&format=json&formatversion=2"
REST = 4 * 3600             # seconds between two of them


def trivia(now=None):
    """One of the day's "Did you know" facts from Wikipedia's front page, every few hours, or nothing."""
    now = now or time.time()
    with memory() as kept:
        was = kept["trivia"]
        if now - (was.get("at") or 0) < REST:
            return {"ok": True, "item": None}
        try:
            page = json.loads(get(TRIVIA)[0] or b"{}")["parse"]["text"]
        except (ValueError, KeyError, TypeError):
            raise Trouble("Wikipedia's facts could not be read.")
        told, item = was.get("told") or [], None
        for li in re.findall(r"<li\b[^>]*>(.*?)</li>", str(page), re.S):
            s = re.sub(r"\s*\([^()]*(pictured|shown|depicted|audio|video)[^()]*\)", "", words(li, 500).replace("\n", " "))
            m = re.fullmatch(r"(?:\.\.\.|…)\s*(that\b.{20,260}\?)", s)
            if not m or SAD.search(s) or hashlib.sha1(s.encode()).hexdigest()[:12] in told:
                continue
            link = re.search(r"<b>\s*<a [^>]*href=\"(/wiki/[^\"]+)\"", li)
            k = hashlib.sha1(s.encode()).hexdigest()[:12]
            item = {"id": k, "kind": "fact", "from": "fact", "source": "Wikipedia", "title": "Did you know…", "text": m[1], "url": urllib.parse.urljoin("https://en.wikipedia.org", html.unescape(link[1])) if link else "", "audio": "", "list": []}
            told = (told + [k])[-500:]
            break
        kept["trivia"] = {"at": now, "told": told}
    return {"ok": True, "item": item}


PICTURES = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "chameleon", "news")
KINDS = ((b"\xff\xd8\xff", "jpeg"), (b"\x89PNG", "png"), (b"RIFF", "webp"))


def picture(url, now=None):
    """One story's picture as a small file. What could not be had is asked for again a day later at the earliest."""
    now = now or time.time()
    os.makedirs(PICTURES, mode=0o700, exist_ok=True)
    for name in os.listdir(PICTURES):
        f = os.path.join(PICTURES, name)
        with contextlib.suppress(OSError):
            if now - os.path.getmtime(f) > (7 * 86400 if os.path.getsize(f) else 86400):
                os.remove(f)
    path = os.path.join(PICTURES, hashlib.sha1(url.encode()).hexdigest()[:20])
    if not web(url):
        raise Trouble("That is not a web address.")
    if not os.path.exists(path):
        body = b""
        try:
            with OPENER.open(urllib.request.Request(urllib.parse.quote(url, safe="%/:=&?~#+!$,;'@()*[]"), headers={"User-Agent": UA, "Accept": "image/jpeg,image/png,image/webp"}), timeout=12) as r:
                body = r.read(8_000_001)
        except (OSError, ValueError, http.client.HTTPException, Trouble):
            pass
        kind = next((k for m, k in KINDS if body.startswith(m)), "") if len(body) <= 8_000_000 else ""
        if kind and shutil.which("magick"):         # small, upright, and dark to bright in full
            try:
                body = subprocess.run(["magick", "-limit", "memory", "256MiB", "-limit", "map", "256MiB", "-limit", "disk", "0", "-limit", "width", "12KP", "-limit", "height", "12KP",
                                       kind + ":-[0]", "-auto-orient", "-thumbnail", "800x800>", "-background", "black", "-flatten", "-normalize", "-quality", "86", "jpeg:-"], input=body, capture_output=True, timeout=20).stdout
            except (OSError, subprocess.SubprocessError):
                body = b""
        elif not kind:
            body = b""
        tmp = "%s.%d" % (path, os.getpid())
        with open(tmp, "wb") as f:
            f.write(body)
        os.replace(tmp, path)
    return {"ok": True, "path": path if os.path.getsize(path) else ""}


def waiting(kept, now):
    return [i for i in kept["missed"].get("items") or [] if isinstance(i, dict) and i.get("id") and (not i.get("at") or now - i["at"] < FRESH)]


def missed(heard=(), now=None):
    """What came and was not heard yet, the newest first, without the ones in heard."""
    with memory() as kept:
        left = [i for i in waiting(kept, now or time.time()) if i["id"] not in set(heard)]
        kept["missed"] = {"items": left}
    return {"ok": True, "items": left}


def check(sources, now=None):
    now = now or time.time()
    with memory() as kept:
        old = kept["feeds"]
        srcs = [s for s in sources if isinstance(s, dict) and web(s.get("url"))][:60]

        def one(s):
            was = old.get(s["url"]) or {}
            head = was.get("head") or {}
            extra = {k: head[h] for k, h in (("If-None-Match", "etag"), ("If-Modified-Since", "modified")) if head.get(h)}
            try:
                return feed_at(s["url"], extra)
            except Trouble as e:
                return str(e)
            except Exception as e:                  # one odd feed never stops the others
                print("news: %s: %r" % (s["url"].split("?")[0], e), file=sys.stderr)
                return "Its feed could not be read."

        with concurrent.futures.ThreadPoolExecutor(6) as pool:
            got = list(pool.map(one, srcs))
        new, latest, errors, keep = [], [], {}, {}
        for s, feed in zip(srcs, got):
            was = old.get(s["url"])
            dress = lambda i: {**i, "source": str(s.get("name") or "")[:60], "kind": s.get("kind"), "from": s["url"]}
            if isinstance(feed, str):
                errors[s["url"]] = feed
                keep[s["url"]] = was
            elif feed is None:
                keep[s["url"]] = was
            else:
                items = [i for i in feed["items"] if counts(s.get("kind"), i)]
                items.sort(key=lambda i: -i["at"])  # stable: a feed without dates keeps its order
                seen = (was or {}).get("seen") or []
                known = set(seen)
                if was:
                    came = [dress(i) for i in items if i["id"] not in known and i["at"] < now + 86400 and (not i["at"] or now - i["at"] < FRESH)]
                    # a topic is in many papers at once: the newest will do. A list made anew each day (no dates) gives its first two
                    new += came[:1] if s.get("kind") == "topic" else came if any(i["at"] for i in came) else came[:2]
                ids = [i["id"] for i in feed["items"]]
                keep[s["url"]] = {"seen": (ids + [k for k in seen if k not in set(ids)])[:SEEN], "items": items[:KEPT], "head": feed["head"]}
            latest += [dress(i) for i in ((keep[s["url"]] or {}).get("items") or [])]
        kept["feeds"] = {k: v for k, v in keep.items() if v}
        here = {s["url"] for s in srcs}             # what nobody has heard yet, for "Catch me up": not of a source that is gone
        pool = {i["id"]: i for i in waiting(kept, now) if i.get("from") in here}
        kept["missed"] = {"items": sorted(({**pool, **{i["id"]: i for i in new}}).values(), key=lambda i: -i["at"])[:60]}
        latest.sort(key=lambda i: -i["at"])
        kept["show"] = {"items": latest[:40]}       # what the radio's news show reads (integrations/radio/systemma_fm/newsroom.py)
    new.sort(key=lambda i: -i["at"])
    return {"ok": True, "new": new, "latest": latest[:40], "errors": errors}


if __name__ == "__main__":
    try:
        if len(sys.argv) == 3 and sys.argv[1] == "find":
            out = find(sys.argv[2])
        elif len(sys.argv) == 3 and sys.argv[1] == "picture":
            out = picture(sys.argv[2])
        elif len(sys.argv) == 2 and sys.argv[1] == "check":
            out = check(json.load(sys.stdin))
        elif len(sys.argv) == 2 and sys.argv[1] == "updates":
            out = updates(json.load(sys.stdin))
        elif len(sys.argv) == 2 and sys.argv[1] == "missed":
            out = missed(json.load(sys.stdin))
        elif len(sys.argv) == 2 and sys.argv[1] == "hello":
            out = hello()
        elif len(sys.argv) == 2 and sys.argv[1] == "fact":
            out = fact(json.load(sys.stdin))
        elif len(sys.argv) == 2 and sys.argv[1] == "trivia":
            out = trivia()
        else:
            sys.exit("usage: news.py find <words> | check < sources.json | updates < list.json | missed < heard.json | hello | trivia | fact < artist.json")
    except Trouble as e:
        out = {"ok": False, "error": str(e)}
    except (OSError, ValueError, TypeError) as e:
        print("news:", repr(e), file=sys.stderr)
        out = {"ok": False, "error": "The news could not be read."}
    print(json.dumps(out, ensure_ascii=False))
