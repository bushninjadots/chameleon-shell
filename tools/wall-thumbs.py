#!/usr/bin/env python3
"""wall-thumbs.py [--flat] [DIR] — small JPEG thumbnails for the wallpaper switcher.

Writes ~/.cache/chameleon/thumbs/<md5 of path>.jpg (320x180 centre crop, used by QML
WallpaperService.thumbFor(), thumbnails, swatches, luminance and Matugen colour seeding).
--flat leaves subfolders out (the Studio looks at one folder at a time).
Existing thumbnails newer than their source are skipped with in-process md5/mtime checks
(no per-file shell helpers); only missing/stale images run ImageMagick, at low priority.
stdout: one JSON line {"dir":…,"count":N}. Exit 3 when ImageMagick (magick) is missing.
"""
import concurrent.futures
import hashlib
import json
import os
import shutil
import subprocess
import sys

HOME = os.environ.get("HOME", os.path.expanduser("~"))
FLAT = sys.argv[1:2] == ["--flat"]
if FLAT:
    del sys.argv[1]
DIR = sys.argv[1] if len(sys.argv) > 1 else HOME + "/Pictures/Wallpapers"
OUT = os.environ.get("CHAMELEON_THUMB_DIR", HOME + "/.cache/chameleon/thumbs")
EXTS = (".jpg", ".jpeg", ".png", ".webp")

if not shutil.which("magick"):
    print("[!] WALL THUMBS // magick not found (install imagemagick)", file=sys.stderr)
    sys.exit(3)


def is_image_file(path):
    # Sniff the magic bytes only when a thumbnail actually needs generating (extensionless images and
    # renamed/corrupt files): a .PNG that is not an image would otherwise make ImageMagick fail every run.
    try:
        with open(path, "rb") as f:
            head = f.read(12)
    except OSError:
        return False
    return (head.startswith(b"\xff\xd8\xff") or head.startswith(b"\x89PNG\r\n\x1a\n")
            or (head[:4] == b"RIFF" and head[8:12] == b"WEBP"))


def collect():
    out = []
    for root, dirs, files in os.walk(DIR, followlinks=True):
        dirs[:] = [] if FLAT else [d for d in dirs if not d.startswith(".")]
        for name in files:
            if name.startswith("."):
                continue
            low = name.lower()
            if not low.endswith(EXTS) and "." in name:
                continue
            out.append(os.path.join(root, name))
    return out


def make_thumb(src):
    h = hashlib.md5(src.encode("utf-8", "surrogateescape")).hexdigest()
    dst = os.path.join(OUT, h + ".jpg")
    try:
        if os.stat(dst).st_mtime >= os.stat(src).st_mtime:
            return False
    except OSError:
        pass
    if not is_image_file(src):
        return False
    tmp = "%s.tmp.%d" % (dst, os.getpid())
    try:
        r = subprocess.run(
            ["magick", "-define", "jpeg:size=640x360", src + "[0]", "-auto-orient",
             "-thumbnail", "320x180^", "-gravity", "center", "-extent", "320x180",
             "-strip", "-quality", "82", "jpg:" + tmp],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if r.returncode == 0:
            os.replace(tmp, dst)
            return True
    except OSError:
        pass
    try:
        os.unlink(tmp)
    except OSError:
        pass
    return False


def main():
    try:
        os.nice(10)
    except OSError:
        pass
    os.makedirs(OUT, exist_ok=True)
    paths = collect()
    jobs = max(1, (os.cpu_count() or 2) // 2)
    with concurrent.futures.ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(make_thumb, paths))
    count = sum(1 for n in os.listdir(OUT) if n.endswith(".jpg"))
    print(json.dumps({"dir": OUT, "count": count}, separators=(",", ":")))


if __name__ == "__main__":
    main()
