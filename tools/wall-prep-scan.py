#!/usr/bin/env python3
"""Chameleon · tools/wall-prep-scan.py
Modes:
  wall-prep-scan.py [--stream] DIR [minW] [minH]
  wall-prep-scan.py --paths MIN_W MIN_H PATH1 [PATH2 ...]
Prints JSON: { isDir, dir, minW, minH, passedCount, files: [{ path, name, w, h, status, portrait, can4x }] }.
"""
import json
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

EXTS = {".jpg", ".jpeg", ".png", ".webp", ".gif", ".avif", ".bmp",
        ".tif", ".tiff", ".svg", ".svgz", ".ico", ".heic", ".heif", ".jxl"}
HAVE_VIPS = shutil.which("vipsheader") is not None
HAVE_MAGICK = shutil.which("magick") is not None
DIM_RE = re.compile(r"(\d+)x(\d+)\s")


def dims_of(path):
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


def inspect_path(path, min_w, min_h):
    name = os.path.basename(path)
    w, h = dims_of(path)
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
    }


def main():
    args = sys.argv[1:]
    stream = args[:1] == ["--stream"]
    if stream:
        args = args[1:]
    if len(args) >= 4 and args[0] == "--paths":
        min_w, min_h = int(args[1]), int(args[2])
        raw_paths = [os.path.expanduser(p) for p in args[3:]]
        dirs = [p for p in raw_paths if os.path.isdir(p)]
        imgs = [p for p in raw_paths if os.path.isfile(p) and os.path.splitext(p)[1].lower() in EXTS]
        if len(dirs) == 1 and not imgs:
            print(json.dumps({"isDir": True, "dir": dirs[0], "minW": min_w, "minH": min_h, "passedCount": 0, "files": []}))
            return
        with ThreadPoolExecutor(max_workers=8) as ex:
            files = list(ex.map(lambda p: inspect_path(p, min_w, min_h), imgs))
        print(json.dumps({"isDir": False, "dir": "", "minW": min_w, "minH": min_h, "passedCount": 0, "files": files}))
        return

    target = os.path.expanduser(args[0] if len(args) > 0 else "~/Pictures")
    min_w = int(args[1]) if len(args) > 1 else 1920
    min_h = int(args[2]) if len(args) > 2 else 1080
    if not os.path.isdir(target):
        print(json.dumps({"isDir": False, "dir": target, "minW": min_w, "minH": min_h, "passedCount": 0, "files": [], "error": "Folder not found"}))
        return
    paths = [
        os.path.join(target, f) for f in sorted(os.listdir(target), key=lambda name: (name.casefold(), name))
        if os.path.isfile(os.path.join(target, f)) and os.path.splitext(f)[1].lower() in EXTS
    ]
    if stream and paths:
        print(json.dumps({"dir": target, "listing": True, "files": [
            {"path": p, "name": os.path.basename(p), "w": 0, "h": 0, "pending": True}
            for p in paths
        ]}), flush=True)
    with ThreadPoolExecutor(max_workers=8) as ex:
        files = list(ex.map(lambda p: inspect_path(p, min_w, min_h), paths))
    passed_dir = os.path.join(target, "passed")
    passed_count = 0
    if os.path.isdir(passed_dir):
        passed_count = sum(1 for f in os.listdir(passed_dir) if os.path.splitext(f)[1].lower() in EXTS)
    print(json.dumps({"isDir": True, "dir": target, "minW": min_w, "minH": min_h, "passedCount": passed_count, "files": files}))


if __name__ == "__main__":
    main()
