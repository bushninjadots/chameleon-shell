"""web.py — the one way the Python tools read something from the internet (cover-fetch, artist-info, art-prefetch,
lyrics-fetch, weather, wallhaven, launcher-translate). Not a program of its own: each tool loads it by its path, since
they run with `python3 -I`, which does not look beside the script.

What comes back is not trusted: nothing but https (an http address becomes https, anything else such as file:// is
refused), never more than `limit` bytes, and a key or a login is not handed on when a site sends us to another one.
"""
import urllib.error
import urllib.parse
import urllib.request

TEXT = 8 * 1024 * 1024          # an answer in JSON
PICTURE = 24 * 1024 * 1024      # a cover, a photo
WALLPAPER = 120 * 1024 * 1024
PRIVATE = {"x-api-key", "authorization", "cookie"}


def https(url):
    parts = urllib.parse.urlsplit(str(url or ""))
    if parts.scheme.lower() not in ("http", "https") or not parts.hostname:
        raise ValueError("not a web address: %.80s" % url)
    return urllib.parse.urlunsplit(("https",) + tuple(parts)[1:])


class Redirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        new = super().redirect_request(req, fp, code, msg, headers, https(newurl))
        if new and urllib.parse.urlsplit(new.full_url).netloc.lower() != urllib.parse.urlsplit(req.full_url).netloc.lower():
            for name in [n for n in new.headers if n.lower() in PRIVATE]:
                del new.headers[name]
        return new


urllib.request.install_opener(urllib.request.build_opener(Redirect))


def read(url, headers=None, timeout=10, limit=TEXT):
    """The bytes at this address. Raises OSError (also for a refusal: urllib.error.HTTPError) or ValueError."""
    req = urllib.request.Request(https(url), headers=headers or {})
    with urllib.request.urlopen(req, timeout=timeout) as answer:
        data = answer.read(limit + 1)
    if len(data) > limit:
        raise ValueError("more than %d MB" % (limit // 1048576))
    return data
