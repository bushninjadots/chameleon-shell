#!/usr/bin/env python3
"""library-fetch.py — public-domain search (Gutendex, Standard Ebooks Atom, Open Library, Archive) & safe download."""
import hashlib, json, os, re, sys, time, urllib.parse, urllib.request
import xml.etree.ElementTree as ET

UA = "chameleon-shell/1.0 (safe-library)"
API_HOSTS = ("gutendex.com", "standardebooks.org", "openlibrary.org", "archive.org")
DOWNLOAD_HOSTS = ("gutenberg.org", "standardebooks.org", "gutendex.com")
CACHE_TTL_SEARCH, CACHE_TTL_OPDS, MAX_DOWNLOAD_BYTES = 600, 86400, 50 * 1024 * 1024
ALLOWED_DL_EXTS = (".epub", ".pdf", ".mobi", ".azw3", ".fb2", ".cbz", ".txt")


def cache_dir():
    base = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
    d = os.path.join(base, "chameleon", "library", "cache")
    os.makedirs(d, exist_ok=True)
    return d


def host_matches(host, allowlist):
    h = (host or "").lower()
    return any(h == r or h.endswith("." + r) for r in allowlist)


def validate_url(url, allowed_hosts):
    if not isinstance(url, str):
        return False
    s = url.strip()
    if not s or any(c.isspace() or ord(c) < 32 for c in s):
        return False
    p = urllib.parse.urlsplit(s)
    if p.scheme != "https" or not p.netloc or "@" in p.netloc:
        return False
    host = (p.hostname or "").lower()
    if not host or not host_matches(host, allowed_hosts):
        return False
    return ".." not in p.path and "%2e%2e" not in (p.path + "?" + p.query).lower()


def fetch_bytes(url, allowed_hosts, timeout=8, max_bytes=16 * 1024 * 1024):
    if not validate_url(url, allowed_hosts):
        raise ValueError(f"URL rejected by allowlist: {url}")

    class SafeRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl):
            joined = urllib.parse.urljoin(req.full_url, newurl)
            if not validate_url(joined, allowed_hosts):
                raise ValueError(f"Blocked redirect target: {joined}")
            return super().redirect_request(req, fp, code, msg, headers, joined)

    opener = urllib.request.build_opener(SafeRedirect)
    with opener.open(urllib.request.Request(url, headers={"User-Agent": UA}), timeout=timeout) as resp:
        if not validate_url(resp.geturl(), allowed_hosts):
            raise ValueError(f"Redirect landed outside allowlist: {resp.geturl()}")
        chunks, total = [], 0
        while True:
            blk = resp.read(65536)
            if not blk:
                break
            total += len(blk)
            if total > max_bytes:
                raise ValueError("Response exceeded maximum byte limit")
            chunks.append(blk)
        return b"".join(chunks), resp.geturl()


def _strip_html(s):
    return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", s or "")).strip()[:280]


def parse_gutendex(data):
    out = []
    for rec in (data or {}).get("results", [])[:18]:
        gid, title = rec.get("id"), (rec.get("title") or "").strip()
        if not title:
            continue
        authors = [a.get("name", "").strip() for a in (rec.get("authors") or []) if a.get("name")]
        fmts = rec.get("formats") or {}
        dl = next((fmts[k] for k in ("application/epub+zip", "application/x-mobipocket-ebook", "text/plain; charset=utf-8")
                   if fmts.get(k) and validate_url(fmts[k], DOWNLOAD_HOSTS)), "")
        cov = fmts.get("image/jpeg", "")
        detail = f"https://www.gutenberg.org/ebooks/{gid}" if gid else ""
        sums = rec.get("summaries") or []
        out.append({
            "id": f"gutenberg:{gid}", "source": "gutenberg", "title": title,
            "author": ", ".join(authors) or "Unknown Author",
            "format": "epub" if dl.endswith(".epub") or "epub" in dl else "ebook",
            "year": "", "isbn": "", "summary": _strip_html(sums[0]) if sums else "", "coverPath": "",
            "coverUrl": cov if validate_url(cov, API_HOSTS + DOWNLOAD_HOSTS) else "", "publicDomain": True,
            "detailUrl": detail if validate_url(detail, API_HOSTS + DOWNLOAD_HOSTS) else "", "downloadUrl": dl, "borrowUrl": "",
        })
    return out


def parse_opds(xml_bytes, query):
    tokens, out = [t.lower() for t in re.split(r"\s+", query or "") if t], []
    try:
        root = ET.fromstring(xml_bytes)
    except ET.ParseError:
        return out
    for el in root.iter():
        if not el.tag.endswith("}entry") and el.tag != "entry":
            continue
        title, authors, summary, eid, dl, cover, detail = "", [], "", "", "", "", ""
        for ch in el:
            tag = ch.tag.split("}", 1)[-1].lower()
            if tag == "title":
                title = "".join(ch.itertext()).strip()
            elif tag == "id":
                eid = "".join(ch.itertext()).strip()
            elif tag == "summary":
                summary = _strip_html("".join(ch.itertext()))
            elif tag == "author":
                authors.extend("".join(s.itertext()).strip() for s in ch if s.tag.split("}", 1)[-1].lower() == "name" and "".join(s.itertext()).strip())
            elif tag == "thumbnail" and not cover:
                u = ch.attrib.get("url", "")
                if validate_url(u, API_HOSTS + DOWNLOAD_HOSTS):
                    cover = u
            elif tag == "link":
                rel, ltype, href = ch.attrib.get("rel", ""), ch.attrib.get("type", ""), ch.attrib.get("href", "")
                if href.startswith("/"):
                    href = "https://standardebooks.org" + href
                if ("acquisition" in rel or rel == "enclosure") and "epub+zip" in ltype and not dl and validate_url(href, DOWNLOAD_HOSTS):
                    dl = href
                elif "image" in rel and not cover and validate_url(href, API_HOSTS + DOWNLOAD_HOSTS):
                    cover = href
                elif (rel == "alternate" or "html" in ltype) and not detail and validate_url(href, API_HOSTS + DOWNLOAD_HOSTS):
                    detail = href
        author_s = ", ".join(authors) or "Unknown Author"
        if not title or (tokens and not all(t in f"{title} {author_s} {summary}".lower() for t in tokens)):
            continue
        out.append({
            "id": "standardebooks:" + hashlib.sha1((eid or title).encode("utf-8")).hexdigest()[:12],
            "source": "standardebooks", "title": title, "author": author_s, "format": "epub",
            "year": "", "isbn": "", "summary": summary, "coverPath": "", "coverUrl": cover,
            "publicDomain": True, "detailUrl": detail or dl, "downloadUrl": dl, "borrowUrl": "",
        })
        if len(out) >= 18:
            break
    return out


def parse_openlibrary(data):
    out = []
    for doc in (data or {}).get("docs", [])[:18]:
        title = (doc.get("title") or "").strip()
        if not title:
            continue
        key, ia_list, cov_id = doc.get("key") or "", doc.get("ia") or [], doc.get("cover_i")
        detail = f"https://openlibrary.org{key}" if key.startswith("/") else ""
        borrow = f"https://archive.org/details/{ia_list[0]}" if ia_list else ""
        cover = f"https://covers.openlibrary.org/b/id/{cov_id}-M.jpg" if cov_id else ""
        isbns = doc.get("isbn") or []
        out.append({
            "id": "openlibrary:" + (key or title), "source": "openlibrary", "title": title,
            "author": ", ".join(a for a in (doc.get("author_name") or [])[:3] if a) or "Unknown Author",
            "format": "openlibrary", "year": str(doc.get("first_publish_year") or ""),
            "isbn": str(isbns[0]) if isbns else "", "summary": "", "coverPath": "",
            "coverUrl": cover if validate_url(cover, API_HOSTS) else "",
            "publicDomain": doc.get("ebook_access") == "public",
            "detailUrl": detail if validate_url(detail, API_HOSTS) else "",
            "downloadUrl": "", "borrowUrl": borrow if validate_url(borrow, API_HOSTS) else "",
        })
    return out


def parse_archive(data):
    out = []
    for doc in ((data or {}).get("response") or {}).get("docs", [])[:18]:
        ident, title = (doc.get("identifier") or "").strip(), (doc.get("title") or "").strip()
        if not ident or not title:
            continue
        creator = doc.get("creator")
        detail = f"https://archive.org/details/{ident}"
        cover = f"https://archive.org/services/img/{ident}"
        out.append({
            "id": "archive:" + ident, "source": "archive", "title": title,
            "author": ", ".join(creator) if isinstance(creator, list) else str(creator or "Unknown Author"),
            "format": "lending", "year": str(doc.get("year") or ""), "isbn": "",
            "summary": _strip_html(str(doc.get("description") or "")), "coverPath": "",
            "coverUrl": cover if validate_url(cover, API_HOSTS) else "", "publicDomain": False,
            "detailUrl": detail if validate_url(detail, API_HOSTS) else "",
            "downloadUrl": "", "borrowUrl": detail if validate_url(detail, API_HOSTS) else "",
        })
    return out


def cmd_search(source, query):
    q = (query or "").strip()
    if not q:
        print(json.dumps({"ok": True, "query": q, "source": source, "books": [], "errors": []}))
        return 0
    cpath = os.path.join(cache_dir(), "q_" + hashlib.sha1(f"{source}\n{q.lower()}".encode()).hexdigest() + ".json")
    if os.path.isfile(cpath) and time.time() - os.path.getmtime(cpath) < CACHE_TTL_SEARCH:
        with open(cpath, encoding="utf-8") as f:
            print(f.read())
            return 0
    enc_q, books, errors = urllib.parse.quote(q), [], []
    if source in ("all", "gutenberg"):
        try:
            raw, _ = fetch_bytes(f"https://gutendex.com/books?search={enc_q}", API_HOSTS, timeout=12)
            books.extend(parse_gutendex(json.loads(raw.decode("utf-8"))))
        except Exception as exc:
            errors.append(f"gutenberg: {exc}")
    if source in ("all", "standardebooks"):
        try:
            se_cache = os.path.join(cache_dir(), "standardebooks-atom.xml")
            if os.path.isfile(se_cache) and time.time() - os.path.getmtime(se_cache) < CACHE_TTL_OPDS:
                with open(se_cache, "rb") as f:
                    xml_b = f.read()
            else:
                xml_b, _ = fetch_bytes("https://standardebooks.org/feeds/atom/new-releases", API_HOSTS, timeout=12)
                with open(se_cache + ".tmp", "wb") as f:
                    f.write(xml_b)
                os.replace(se_cache + ".tmp", se_cache)
            books.extend(parse_opds(xml_b, q))
        except Exception as exc:
            errors.append(f"standardebooks: {exc}")
    if source in ("all", "openlibrary"):
        try:
            raw, _ = fetch_bytes(f"https://openlibrary.org/search.json?q={enc_q}&limit=16", API_HOSTS, timeout=12)
            books.extend(parse_openlibrary(json.loads(raw.decode("utf-8"))))
        except Exception as exc:
            errors.append(f"openlibrary: {exc}")
    if source in ("all", "archive"):
        try:
            aq = urllib.parse.quote(f"({q}) AND mediatype:texts")
            raw, _ = fetch_bytes(f"https://archive.org/advancedsearch.php?q={aq}&fl[]=identifier&fl[]=title&fl[]=creator&fl[]=year&fl[]=description&rows=12&output=json", API_HOSTS, timeout=12)
            books.extend(parse_archive(json.loads(raw.decode("utf-8"))))
        except Exception as exc:
            errors.append(f"archive: {exc}")
    res = {"ok": len(books) > 0 or not errors, "query": q, "source": source, "books": books, "errors": errors}
    if res["ok"]:
        with open(cpath + ".tmp", "w", encoding="utf-8") as f:
            json.dump(res, f)
        os.replace(cpath + ".tmp", cpath)
    print(json.dumps(res))
    return 0


def cmd_download(url, books_dir, slug):
    if not validate_url(url, DOWNLOAD_HOSTS):
        print(json.dumps({"ok": False, "path": "", "error": "URL not in public-domain download allowlist"}))
        return 1
    safe_name = re.sub(r"[^a-z0-9._-]+", "-", (slug or "book").lower()).strip("-.") or "book"
    ext = next((e for e in ALLOWED_DL_EXTS if urllib.parse.urlsplit(url).path.lower().endswith(e)), ".epub")
    dest_dir = os.path.realpath(os.path.expanduser(books_dir))
    os.makedirs(dest_dir, exist_ok=True)
    target = os.path.realpath(os.path.join(dest_dir, safe_name + ext))
    if not target.startswith(dest_dir + os.sep):
        print(json.dumps({"ok": False, "path": "", "error": "Invalid destination path"}))
        return 1
    try:
        data, _ = fetch_bytes(url, DOWNLOAD_HOSTS, timeout=20, max_bytes=MAX_DOWNLOAD_BYTES)
        with open(target + ".tmp", "wb") as f:
            f.write(data)
        os.replace(target + ".tmp", target)
        print(json.dumps({"ok": True, "path": target, "error": ""}))
        return 0
    except Exception as exc:
        print(json.dumps({"ok": False, "path": "", "error": str(exc)}))
        return 1


def main():
    if len(sys.argv) < 2:
        return 2
    if sys.argv[1] == "search" and len(sys.argv) >= 4:
        return cmd_search(sys.argv[2], sys.argv[3])
    if sys.argv[1] == "download" and len(sys.argv) >= 5:
        return cmd_download(sys.argv[2], sys.argv[3], sys.argv[4])
    return 2


if __name__ == "__main__":
    sys.exit(main())
