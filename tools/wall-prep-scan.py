#!/usr/bin/env python3
"""Chameleon · tools/wall-prep-scan.py
Modes:
  wall-prep-scan.py [--stream] [--pick PATH] DIR [minW] [minH]
  wall-prep-scan.py --paths MIN_W MIN_H PATH1 [PATH2 ...]
Prints JSON: { isDir, dir, minW, minH, passedCount, files: [{ path, name, w, h, status, portrait, can4x, thumb,
size, mtime, animated }], dirs }. w and h are as the picture is shown: a photo the camera stored on its side is turned.
--pick adds one picked file of that folder even when its name has no image extension.

Dimensions come from fast in-process header parsing for JPEG/PNG/WebP/GIF/BMP (no subprocess per
image) and are cached by path+mtime+size in ~/.cache/chameleon/dims2.tsv. Exotic formats (AVIF, TIFF,
SVG, ...) still fall back to vipsheader/ImageMagick. A 3,500-image folder scans in well under a second
instead of ~1 minute.
"""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

EXTS = {".jpg", ".jpeg", ".png", ".webp", ".gif", ".avif", ".bmp",
        ".tif", ".tiff", ".svg", ".svgz", ".ico", ".heic", ".heif", ".jxl"}
COMMON_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".gif", ".bmp"}
HAVE_VIPS = shutil.which("vipsheader") is not None
HAVE_MAGICK = shutil.which("magick") is not None
DIM_RE = re.compile(r"(\d+)x(\d+)\s")
HOME = os.path.expanduser("~")
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME", os.path.join(HOME, ".cache")), "chameleon", "dims2.tsv")
THUMB_DIR = os.path.join(HOME, ".cache", "chameleon", "thumbs")
SOF_MARKERS = {0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF}


def _le(head, off, n):
    return int.from_bytes(head[off:off + n], "little")


def exif_sideways(seg):
    """True when a JPEG APP1 segment says the picture is stored on its side (orientation 5 to 8)."""
    if seg[:6] != b"Exif\0\0" or seg[6:8] not in (b"II", b"MM"):
        return False
    order = "little" if seg[6:8] == b"II" else "big"
    num = lambda off, n: int.from_bytes(seg[off:off + n], order)
    ifd = 6 + num(10, 4)
    for i in range(min(num(ifd, 2), 64)):
        at = ifd + 2 + i * 12
        if num(at, 2) == 0x0112:
            return 5 <= num(at + 8, 2) <= 8
    return False


def is_animated(path, ext):
    """GIFs, and WebPs whose header says so."""
    if ext != ".webp":
        return ext == ".gif"
    try:
        with open(path, "rb") as f:
            head = f.read(21)
        return len(head) == 21 and head[12:16] == b"VP8X" and bool(head[20] & 2)
    except OSError:
        return False


def parse_header_dims(path):
    """Return (w, h) from the file header for common formats, or None when unreadable/unsupported."""
    try:
        with open(path, "rb") as f:
            head = f.read(64)
            if len(head) < 12:
                return None
            if head[:2] == b"\xff\xd8":
                # JPEG: walk markers until a Start-Of-Frame segment (height/width big-endian after length)
                f.seek(2)
                sideways = False
                while True:
                    b = f.read(1)
                    if not b:
                        return None
                    if b != b"\xff":
                        continue
                    marker = f.read(1)
                    while marker == b"\xff":
                        marker = f.read(1)
                    if not marker:
                        return None
                    m = marker[0]
                    if m in (0xD8, 0xD9) or 0xD0 <= m <= 0xD7:
                        continue
                    if m == 0xDA:
                        return None
                    ln = f.read(2)
                    if len(ln) < 2:
                        return None
                    length = (ln[0] << 8) | ln[1]
                    if length < 2:
                        return None
                    if m in SOF_MARKERS:
                        data = f.read(5)
                        if len(data) < 5:
                            return None
                        h = (data[1] << 8) | data[2]
                        w = (data[3] << 8) | data[4]
                        return ((h, w) if sideways else (w, h)) if w > 0 and h > 0 else None
                    if m == 0xE1 and not sideways:
                        sideways = exif_sideways(f.read(length - 2))
                    else:
                        f.seek(length - 2, 1)
            if head[:8] == b"\x89PNG\r\n\x1a\n" and len(head) >= 24:
                return int.from_bytes(head[16:20], "big"), int.from_bytes(head[20:24], "big")
            if head[:6] in (b"GIF87a", b"GIF89a"):
                return _le(head, 6, 2), _le(head, 8, 2)
            if head[:2] == b"BM" and len(head) >= 26:
                return abs(int.from_bytes(head[18:22], "little", signed=True)), abs(int.from_bytes(head[22:26], "little", signed=True))
            if head[:4] == b"RIFF" and head[8:12] == b"WEBP":
                fourcc = head[12:16] if len(head) >= 16 else b""
                if fourcc == b"VP8X" and len(head) >= 30:
                    return _le(head, 24, 3) + 1, _le(head, 27, 3) + 1
                if fourcc == b"VP8 " and len(head) >= 30 and head[23:26] == b"\x9d\x01\x2a":
                    return _le(head, 26, 2) & 0x3FFF, _le(head, 28, 2) & 0x3FFF
                if fourcc == b"VP8L" and len(head) >= 25 and head[20] == 0x2F:
                    bits = _le(head, 21, 4)
                    return (bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1
            return None
    except OSError:
        return None


def fallback_dims(path):
    """Slow path for exotic formats: vipsheader, then ImageMagick."""
    if HAVE_VIPS:
        try:
            r = subprocess.run(["vipsheader", path], capture_output=True, text=True, timeout=6)
            m = DIM_RE.search(r.stdout)
            if m:
                return int(m.group(1)), int(m.group(2))
        except (OSError, subprocess.SubprocessError):
            pass
    if HAVE_MAGICK:
        try:
            r = subprocess.run(["magick", "identify", "-ping", "-format", "%w %h", "--", path + "[0]"],
                               capture_output=True, text=True, timeout=6)
            parts = r.stdout.strip().split()
            if len(parts) == 2 and parts[0].isdigit() and parts[1].isdigit():
                return int(parts[0]), int(parts[1])
        except (OSError, subprocess.SubprocessError):
            pass
    return 0, 0


def read_dims(path, ext):
    dims = parse_header_dims(path)
    return dims if dims else (0, 0) if ext in COMMON_EXTS else fallback_dims(path)


def load_cache():
    cache = {}
    try:
        with open(CACHE, "r", encoding="utf-8", errors="replace") as f:
            for line in f:
                parts = line.rstrip("\n").split("\t")
                if len(parts) == 5:
                    try:
                        cache[parts[0]] = (int(parts[1]), int(parts[2]), int(parts[3]), int(parts[4]))
                    except ValueError:
                        pass
    except OSError:
        pass
    return cache


def save_cache(cache):
    try:
        os.makedirs(os.path.dirname(CACHE), exist_ok=True)
        tmp = "%s.tmp.%d" % (CACHE, os.getpid())
        with open(tmp, "w", encoding="utf-8") as f:
            for path, row in cache.items():
                if any(ch in path for ch in ("\t", "\n", "\r")):
                    continue
                f.write("%s\t%d\t%d\t%d\t%d\n" % (path, row[0], row[1], row[2], row[3]))
        os.replace(tmp, CACHE)
    except OSError:
        pass


def _thumb_names():
    try:
        return {n for n in os.listdir(THUMB_DIR) if n.endswith(".jpg")}
    except OSError:
        return set()


_THUMBS = None


def thumb_for(path, mtime=0):
    global _THUMBS
    if _THUMBS is None:
        _THUMBS = _thumb_names()
    digest = hashlib.md5(path.encode("utf-8", "surrogateescape")).hexdigest()
    name = digest + ".jpg"
    if name not in _THUMBS:
        return ""
    thumb = os.path.join(THUMB_DIR, name)
    try:
        return "file://" + thumb if os.stat(thumb).st_mtime >= mtime else ""   # older than its picture: out of date
    except OSError:
        return ""


def cached_dims(path, st, cache, updates):
    mtime, size = st.st_mtime_ns, st.st_size
    row = cache.get(path)
    if row and row[0] == mtime and row[1] == size:
        return row[2], row[3]
    ext = os.path.splitext(path)[1].lower()
    w, h = read_dims(path, ext)
    updates[path] = (mtime, size, w, h)
    return w, h


def inspect_path(path, min_w, min_h, cache=None, updates=None, st=None):
    name = os.path.basename(path)
    if st is None:
        try:
            st = os.stat(path)
        except OSError:
            st = None
    if st is not None and cache is not None and updates is not None:
        w, h = cached_dims(path, st, cache, updates)
    else:
        w, h = read_dims(path, os.path.splitext(name)[1].lower())
    if w <= 0 or h <= 0:
        status = "invalid"
    elif h > w:
        status = "portrait"
    elif w >= min_w and h >= min_h:
        status = "pass"
    elif w * 4 >= min_w and h * 4 >= min_h:
        status = "upscalable"
    else:
        status = "small"
    return {
        "path": path,
        "name": name,
        "w": w,
        "h": h,
        "status": status,
        "portrait": h > w and w > 0,
        "can4x": w > 0 and h > 0 and (w * 4 >= min_w and h * 4 >= min_h),
        "thumb": thumb_for(path, st.st_mtime if st else 0),
        "size": st.st_size if st else 0,
        "mtime": int(st.st_mtime * 1000) if st else 0,
        "animated": is_animated(path, os.path.splitext(name)[1].lower()),
    }


def inspect_with_cache(args):
    path, min_w, min_h, cache, updates = args
    try:
        st = os.stat(path)
    except OSError:
        st = None
    return inspect_path(path, min_w, min_h, cache, updates, st)


def main():
    args = sys.argv[1:]
    stream = args[:1] == ["--stream"]
    if stream:
        args = args[1:]
    pick = ""
    if args[:1] == ["--pick"] and len(args) > 1:
        pick, args = args[1], args[2:]
    cache = load_cache()
    updates = {}
    if len(args) >= 4 and args[0] == "--paths":
        min_w, min_h = int(args[1]), int(args[2])
        raw_paths = [os.path.expanduser(p) for p in args[3:]]
        dirs = [p for p in raw_paths if os.path.isdir(p)]
        imgs = [p for p in raw_paths if os.path.isfile(p) and os.path.splitext(p)[1].lower() in EXTS]
        if len(dirs) == 1 and not imgs:
            print(json.dumps({"isDir": True, "dir": dirs[0], "minW": min_w, "minH": min_h, "passedCount": 0, "files": []}))
            return
        with ThreadPoolExecutor(max_workers=8) as ex:
            files = list(ex.map(inspect_with_cache, [(p, min_w, min_h, cache, updates) for p in imgs]))
        if updates:
            cache.update(updates)
            save_cache(cache)
        print(json.dumps({"isDir": False, "dir": "", "minW": min_w, "minH": min_h, "passedCount": 0, "files": files}))
        return

    target = os.path.expanduser(args[0] if len(args) > 0 else "~/Pictures")
    min_w = int(args[1]) if len(args) > 1 else 1920
    min_h = int(args[2]) if len(args) > 2 else 1080
    if not os.path.isdir(target):
        print(json.dumps({"isDir": False, "dir": target, "minW": min_w, "minH": min_h, "passedCount": 0, "files": [], "error": "Folder not found"}))
        return
    entries, dirs = [], []
    try:
        with os.scandir(target) as it:
            for e in it:
                if not e.name.startswith(".") and e.is_dir():
                    dirs.append(e.name)
                    continue
                if not e.name.lower().endswith(tuple(EXTS)) and e.path != pick:
                    continue
                try:
                    if not e.is_file(follow_symlinks=True):
                        continue
                    entries.append((e.name, e.path, e.stat(follow_symlinks=True)))
                except OSError:
                    continue
    except OSError:
        pass
    entries.sort(key=lambda item: (item[0].casefold(), item[0]))
    dirs.sort(key=str.casefold)
    if stream and entries:
        print(json.dumps({"dir": target, "listing": True, "dirs": dirs, "files": [
            {"path": p, "name": n, "w": 0, "h": 0, "pending": True, "thumb": thumb_for(p, st.st_mtime),
             "size": st.st_size, "mtime": int(st.st_mtime * 1000), "animated": n.lower().endswith(".gif")}
            for n, p, st in entries
        ]}), flush=True)
    with ThreadPoolExecutor(max_workers=8) as ex:
        files = list(ex.map(lambda item: inspect_path(item[1], min_w, min_h, cache, updates, item[2]), entries))
    if updates:
        cache.update(updates)
        save_cache(cache)
    passed_dir = os.path.join(target, "passed")
    passed_count = 0
    if os.path.isdir(passed_dir):
        passed_count = sum(1 for f in os.listdir(passed_dir) if os.path.splitext(f)[1].lower() in EXTS)
    print(json.dumps({"isDir": True, "dir": target, "minW": min_w, "minH": min_h, "passedCount": passed_count, "dirs": dirs, "files": files}))


if __name__ == "__main__":
    main()
