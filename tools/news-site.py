#!/usr/bin/env python3
# Chameleon · tools/news-site.py — one thing about the website that is open (services/NewsService.qml), only when that is switched on.
# The browser's own list of visited pages (a copy, read on this computer) says which site was opened in the last minutes; a private
# window is not in it. Only the name of the site leaves the computer, to Wikipedia: "github", never the page. Which article is the
# right one is not guessed: it has to link to the site itself. Prints {"ok":true,"item":{…}|null}, never the same thing twice.
import glob, hashlib, importlib.util, json, os, re, shutil, sqlite3, sys, tempfile, time, urllib.parse

_spec = importlib.util.spec_from_file_location("news", os.path.join(os.path.dirname(os.path.abspath(__file__)), "news.py"))
N = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(N)

HOME = os.path.expanduser("~")
FOX = [".mozilla/firefox", ".config/mozilla/firefox", ".zen", ".config/zen", ".librewolf", ".floorp", ".waterfox"]
CHROME = [".config/" + p for p in ("google-chrome", "chromium", "BraveSoftware/Brave-Browser", "vivaldi", "microsoft-edge", "opera", "thorium", "helium")]
RECENT = 180                # seconds: older than this is not "the site you are on"
WEEK = 7 * 86400
# not worth a word aloud, or nobody's business in a room with others
NOT = re.compile(r"porn|xxx|sex|hentai|nsfw|escort|onlyfans|chaturbate|xvideos|xhamster|dating|tinder|grindr|bank|paypal|casino|poker|\bbet|health|clinic|doctor|hospital|therap|pharma|lawyer|gov$|mail", re.I)
TWO = re.compile(r"\.(co|com|org|net|ac|gov|edu)\.[a-z]{2}$")


def visited(now):
    """The address opened last, in any browser, or "". """
    best = (0, "")
    files = [(f, "SELECT last_visit_date/1000000.0, url FROM moz_places WHERE last_visit_date IS NOT NULL ORDER BY last_visit_date DESC LIMIT 1") for d in FOX for f in glob.glob(os.path.join(HOME, d, "*", "places.sqlite"))]
    files += [(f, "SELECT last_visit_time/1000000.0-11644473600, url FROM urls ORDER BY last_visit_time DESC LIMIT 1") for d in CHROME for f in glob.glob(os.path.join(HOME, d, "*", "History"))]
    for f, ask in files:
        new = max((os.path.getmtime(p) for p in (f, f + "-wal") if os.path.exists(p)), default=0)
        if now - new > RECENT + 120:
            continue
        with tempfile.TemporaryDirectory(prefix="chameleon-site-", dir=os.environ.get("XDG_RUNTIME_DIR")) as d:      # the browser holds the file: read a copy
            try:
                for end in ("", "-wal"):
                    if os.path.exists(f + end):
                        shutil.copyfile(f + end, os.path.join(d, "h" + end))
                db = sqlite3.connect(os.path.join(d, "h"))
                row = db.execute(ask).fetchone()
                db.close()
            except (OSError, sqlite3.Error):
                continue
        if row and row[0] and row[0] > best[0]:
            best = (row[0], str(row[1]))
    return best[1] if now - best[0] < RECENT else ""


def site(url):
    """("github.com", "github") of an address, or None for what is not a public site or not to be spoken of."""
    p = urllib.parse.urlsplit(url)
    host = (p.hostname or "").lower().removeprefix("www.")
    if p.scheme not in ("http", "https") or not re.search(r"\.[a-z]{2,}$", host) or re.search(r"\.(local|lan|internal|home|test|localhost|onion)$", host) or NOT.search(host):
        return None
    parts = host.split(".")
    parts = parts[-3:] if TWO.search(host) else parts[-2:]
    return (".".join(parts), parts[0]) if len(parts) > 1 and len(parts[0]) > 1 else None


def article(domain, name):
    """What Wikipedia says about the site, or None. The article has to link to the site."""
    for title in dict.fromkeys((name, domain)):
        ask = {"action": "query", "titles": title, "redirects": 1, "prop": "extracts|extlinks|info", "inprop": "url", "explaintext": 1, "elquery": domain, "ellimit": 20, "format": "json", "formatversion": 2}
        try:
            page = json.loads(N.get("https://en.wikipedia.org/w/api.php?" + urllib.parse.urlencode(ask))[0] or b"{}")["query"]["pages"][0]
        except (ValueError, KeyError, IndexError, TypeError):
            continue
        links = [urllib.parse.urlsplit(str(l.get("url") or "")).hostname or "" for l in page.get("extlinks") or []]
        text = str(page.get("extract") or "")
        if any(h.lower().removeprefix("www.") == domain for h in links) and not re.search(r"\b(porn\w*|adult|dating|gambling|escort)\b", text[:600], re.I):
            return {"name": re.sub(r"\s*\([^)]*\)$", "", str(page.get("title") or name)), "wiki": page.get("fullurl"), "story": [["", re.sub(r"^=+.*=+$", "", text, flags=re.M)]]}
    return None


def look(now=None):
    now = now or time.time()
    none = {"ok": True, "item": None}
    with N.memory() as kept:
        was = kept["sites"]
        seen = {k: v for k, v in (was.get("seen") or {}).items() if now - v < WEEK}
        if now - (was.get("at") or 0) < N.GAP:
            return none
        here = site(visited(now))
        if not here or here[0] in seen:
            return none
        seen[here[0]] = now
        kept["sites"] = {**was, "seen": seen}
        who = article(*here)
        told = was.get("told") or []
        key = lambda s: hashlib.sha1(s.encode()).hexdigest()[:12]
        s = next((s for s in N.facts(who) if key(s) not in told), None) if who else None
        if not s:
            return none
        kept["sites"] = {"at": now, "seen": seen, "told": (told + [key(s)])[-500:]}
    return {"ok": True, "item": {"id": key(s), "kind": "site", "from": "site", "source": N.words(who["name"], 60), "title": "The site you're on", "text": s, "url": N.web(who["wiki"]), "audio": "", "list": []}}


if __name__ == "__main__":
    try:
        out = look()
    except N.Trouble as e:
        out = {"ok": False, "error": str(e)}
    print(json.dumps(out, ensure_ascii=False))
