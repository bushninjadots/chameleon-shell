#!/usr/bin/env python3
"""Chameleon · tools/wall-zones.py — sample per-zone wallpaper WCAG luminance with caching."""
import json, os, re, shutil, subprocess, sys

ZONES_FALLBACK = {k: 0.15 for k in ("top", "bottom", "left", "right", "center", "tl", "tr", "bl", "br", "global")}


def lin(c):
    c = max(0.0, min(1.0, c / 255.0))
    return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4


def luma(r, g, b):
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)


def load_cache(path):
    try:
        data = json.load(open(path))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def save_cache(path, cache):
    if len(cache) > 128:
        keys = list(cache.keys())[-128:]
        cache = {k: cache[k] for k in keys}
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        json.dump(cache, f)
    os.replace(tmp, path)


def compute_zones(img_path):
    if not shutil.which("magick") or not os.path.isfile(img_path):
        return dict(ZONES_FALLBACK)
    res = subprocess.run(
        ["magick", img_path, "-delete", "1--1", "-resize", "12x8!", "-colorspace", "sRGB", "-depth", "8", "txt:-"],
        capture_output=True, text=True, timeout=8
    )
    if res.returncode != 0:
        return dict(ZONES_FALLBACK)
    buckets = {k: [] for k in ZONES_FALLBACK}
    for line in res.stdout.splitlines():
        m = re.match(r"^\s*(\d+),(\d+):\s*\((\d+),(\d+),(\d+)", line)
        if not m:
            continue
        x, y = int(m.group(1)), int(m.group(2))
        lum = luma(int(m.group(3)), int(m.group(4)), int(m.group(5)))
        buckets["global"].append(lum)
        if y <= 1:
            buckets["top"].append(lum)
        if y >= 6:
            buckets["bottom"].append(lum)
        if x <= 1:
            buckets["left"].append(lum)
        if x >= 10:
            buckets["right"].append(lum)
        if 3 <= x <= 8 and 2 <= y <= 5:
            buckets["center"].append(lum)
        if x < 4 and y < 3:
            buckets["tl"].append(lum)
        if x >= 8 and y < 3:
            buckets["tr"].append(lum)
        if x < 4 and y >= 5:
            buckets["bl"].append(lum)
        if x >= 8 and y >= 5:
            buckets["br"].append(lum)
    return {k: round(sum(v) / len(v), 4) if v else 0.15 for k, v in buckets.items()}


def main():
    args = sys.argv[1:]
    if not args:
        print(json.dumps({"ok": False, "zones": ZONES_FALLBACK}))
        return 2
    img = os.path.realpath(args[0])
    cache_path = args[args.index("--cache") + 1] if "--cache" in args else os.path.join(
        os.path.expanduser("~"), ".cache", "chameleon", "wall-zones.json"
    )
    try:
        mtime = os.stat(img).st_mtime_ns
    except OSError:
        print(json.dumps({"ok": True, "cached": False, "zones": ZONES_FALLBACK}))
        return 0
    cache = load_cache(cache_path)
    hit = cache.get(img)
    if isinstance(hit, dict) and hit.get("mtime") == mtime and isinstance(hit.get("zones"), dict):
        print(json.dumps({"ok": True, "cached": True, "zones": hit["zones"]}))
        return 0
    zones = compute_zones(img)
    cache[img] = {"mtime": mtime, "zones": zones}
    try:
        save_cache(cache_path, cache)
    except OSError:
        pass
    print(json.dumps({"ok": True, "cached": False, "zones": zones}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
