#!/usr/bin/env python3
"""library-scan.py — offline local e-book scanner & EPUB/FB2 metadata extractor for Chameleon."""
import argparse, hashlib, json, os, posixpath, re, shutil, sys, time, zipfile
import xml.etree.ElementTree as ET

EXTS = {".epub", ".pdf", ".mobi", ".azw3", ".fb2", ".cbz"}
MAX_COVER_BYTES = 8 * 1024 * 1024
MAX_OPF_BYTES = 2 * 1024 * 1024


def data_root():
    base = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
    return os.path.join(base, "chameleon", "library")


def clean_filename_meta(path):
    stem = os.path.splitext(os.path.basename(path))[0]
    cleaned = re.sub(r"[_\.]+", " ", stem).strip()
    m_dash = re.match(r"^\s*(.+?)\s+-\s+(.+?)\s*$", cleaned)
    if m_dash:
        return m_dash.group(2).strip(), m_dash.group(1).strip()
    m_paren = re.match(r"^\s*(.+?)\s*\(([^()]{2,60})\)\s*$", cleaned)
    if m_paren:
        return m_paren.group(1).strip(), m_paren.group(2).strip()
    return cleaned or os.path.basename(path), "Unknown Author"


def safe_zip_path(base_dir, rel_href):
    if not rel_href or rel_href.startswith("/") or "\\" in rel_href:
        return ""
    norm = posixpath.normpath(posixpath.join(base_dir, rel_href) if base_dir else rel_href)
    return "" if norm in ("", ".", "..") or norm.startswith(("../", "/")) else norm


def local_tag(el):
    return el.tag.split("}", 1)[-1].lower() if isinstance(el.tag, str) else ""


def extract_isbn(texts):
    for raw in texts:
        digits = re.sub(r"[^0-9Xx]", "", raw or "")
        if len(digits) in (10, 13):
            return digits.upper()
    return ""


def parse_epub(path, covers_dir):
    title, author = clean_filename_meta(path)
    meta = {"title": title, "author": author, "isbn": "", "summary": "", "coverPath": ""}
    try:
        with zipfile.ZipFile(path, "r") as zf:
            names = set(zf.namelist())
            if "META-INF/container.xml" not in names:
                return meta
            croot = ET.fromstring(zf.read("META-INF/container.xml")[:262144])
            opf_path = next((safe_zip_path("", el.attrib.get("full-path", ""))
                             for el in croot.iter() if local_tag(el) == "rootfile" and el.attrib.get("full-path")), "")
            if not opf_path or opf_path not in names:
                return meta
            opf_root = ET.fromstring(zf.read(opf_path)[:MAX_OPF_BYTES])
            opf_dir = posixpath.dirname(opf_path)
            creators, idents, cover_id = [], [], ""
            for el in opf_root.iter():
                tag, txt = local_tag(el), "".join(el.itertext()).strip()
                if tag == "title" and txt and meta["title"] == title:
                    meta["title"] = txt
                elif tag == "creator" and txt:
                    creators.append(txt)
                elif tag == "identifier" and txt:
                    idents.append(txt)
                elif tag == "description" and txt and not meta["summary"]:
                    meta["summary"] = re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", txt)).strip()[:280]
                elif tag == "meta" and el.attrib.get("name") == "cover" and el.attrib.get("content"):
                    cover_id = el.attrib["content"]
            if creators:
                meta["author"] = ", ".join(creators[:3])
            meta["isbn"] = extract_isbn(idents)

            cover_href = ""
            for el in opf_root.iter():
                if local_tag(el) != "item":
                    continue
                href, props = el.attrib.get("href", ""), el.attrib.get("properties", "")
                mtype, iid = el.attrib.get("media-type", ""), el.attrib.get("id", "")
                if "cover-image" in props.split() or (cover_id and iid == cover_id):
                    cover_href = href
                    break
                if not cover_href and mtype.startswith("image/") and "cover" in iid.lower():
                    cover_href = href
            zcover = safe_zip_path(opf_dir, cover_href)
            if zcover and zcover in names and zf.getinfo(zcover).file_size <= MAX_COVER_BYTES:
                ext = os.path.splitext(zcover)[1].lower()
                if ext in (".jpg", ".jpeg", ".png", ".webp", ".gif"):
                    os.makedirs(covers_dir, exist_ok=True)
                    digest = hashlib.sha1(os.path.realpath(path).encode("utf-8")).hexdigest()[:16]
                    out_cover = os.path.join(covers_dir, digest + ext)
                    tmp_cover = out_cover + ".tmp"
                    with open(tmp_cover, "wb") as f:
                        f.write(zf.read(zcover)[:MAX_COVER_BYTES])
                    os.replace(tmp_cover, out_cover)
                    meta["coverPath"] = out_cover
    except (OSError, zipfile.BadZipFile, ET.ParseError, KeyError, ValueError):
        pass
    return meta


def parse_fb2(path):
    title, author = clean_filename_meta(path)
    meta = {"title": title, "author": author, "isbn": "", "summary": "", "coverPath": ""}
    try:
        with open(path, "rb") as f:
            root = ET.fromstring(f.read(524288))
        for el in root.iter():
            tag = local_tag(el)
            if tag == "book-title":
                t = "".join(el.itertext()).strip()
                if t:
                    meta["title"] = t
            elif tag == "author":
                parts = ["".join(c.itertext()).strip() for c in el if local_tag(c) in ("first-name", "middle-name", "last-name")]
                parts = [p for p in parts if p]
                if parts:
                    meta["author"] = " ".join(parts)
                    break
    except (OSError, ET.ParseError, ValueError):
        pass
    return meta


def detect_readers():
    found = [r for r in ("foliate", "readest") if shutil.which(r)]
    if shutil.which("ebook-viewer") or shutil.which("calibre"):
        found.append("calibre")
    if shutil.which("xdg-open"):
        found.append("xdg-open")
    return found


def scan_dir(books_dir, covers_dir):
    real_root = os.path.realpath(books_dir)
    if not os.path.isdir(real_root):
        return []
    books = []
    for cur, dirs, files in os.walk(real_root):
        dirs[:] = sorted(d for d in dirs if not d.startswith(".") and os.path.realpath(os.path.join(cur, d)).startswith(real_root))
        for name in sorted(files):
            ext = os.path.splitext(name)[1].lower()
            if name.startswith(".") or ext not in EXTS:
                continue
            real = os.path.realpath(os.path.join(cur, name))
            if not (real.startswith(real_root + os.sep) or real == real_root):
                continue
            try:
                st = os.stat(real)
            except OSError:
                continue
            if ext == ".epub":
                meta = parse_epub(real, covers_dir)
            elif ext == ".fb2":
                meta = parse_fb2(real)
            else:
                t, a = clean_filename_meta(real)
                meta = {"title": t, "author": a, "isbn": "", "summary": "", "coverPath": ""}
            books.append({
                "id": "local:" + hashlib.sha1(real.encode("utf-8")).hexdigest()[:16],
                "source": "local",
                "title": meta["title"],
                "author": meta["author"],
                "format": ext.lstrip("."),
                "path": real,
                "size": st.st_size,
                "mtime": int(st.st_mtime),
                "isbn": meta["isbn"],
                "summary": meta["summary"],
                "coverPath": meta["coverPath"],
                "coverUrl": "",
                "publicDomain": False,
                "detailUrl": "",
                "downloadUrl": "",
                "borrowUrl": "",
            })
    books.sort(key=lambda b: (-b["mtime"], b["title"].lower()))
    return books


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", default=os.path.expanduser("~/Books"))
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--read-cache", action="store_true")
    args = ap.parse_args()

    books_dir = os.path.expanduser(args.dir)
    root = data_root()
    index_path = os.path.join(root, "index.json")
    os.makedirs(root, exist_ok=True)
    if args.read_cache and not args.force and os.path.isfile(index_path):
        try:
            with open(index_path, encoding="utf-8") as f:
                cached = json.load(f)
            if cached.get("booksDir") == os.path.realpath(books_dir) or not os.path.isdir(books_dir):
                cached["readers"] = detect_readers()
                print(json.dumps(cached))
                return 0
        except (OSError, ValueError):
            pass

    payload = {
        "version": 1,
        "booksDir": os.path.realpath(books_dir) if os.path.exists(books_dir) else books_dir,
        "dirExists": os.path.isdir(books_dir),
        "scannedAt": int(time.time()),
        "readers": detect_readers(),
        "books": scan_dir(books_dir, os.path.join(root, "covers")),
        "error": "",
    }
    tmp = index_path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(payload, f)
    os.replace(tmp, index_path)
    print(json.dumps(payload))
    return 0


if __name__ == "__main__":
    sys.exit(main())
