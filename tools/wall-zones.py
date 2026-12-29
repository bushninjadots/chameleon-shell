#!/usr/bin/env python3
"""Chameleon · tools/wall-zones.py — sample per-zone wallpaper WCAG luminance with caching.

wall-zones.py IMAGE [--screen WxH] [--cache PATH]
zones: nine coarse zones + global (HUD scrims). grid: GW x GH linear luminance cells over the image as the screen shows
it (cropped to fill WxH, centred, like the wallpaper daemon), so a desktop widget can read what is behind it; rgb: the
same cells as 0xRRGGBB, for its colours."""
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


GW, GH = 48, 27
VERSION = 3


def compute_zones(img_path, screen):
    """-> (zones, grid). grid is a flat row-major list of GW*GH luminances, or None."""
    if not shutil.which("magick") or not os.path.isfile(img_path):
        return dict(ZONES_FALLBACK), None
    sw, sh = screen
    # fill-crop to the screen's aspect at grid resolution (cells stay square-ish for 16:9)
    gw, gh = GW, max(1, round(GW * sh / sw))
    res = subprocess.run(
        ["magick", img_path, "-delete", "1--1", "-resize", f"{gw}x{gh}^", "-gravity", "center", "-extent", f"{gw}x{gh}",
         "-colorspace", "sRGB", "-depth", "8", "txt:-"],
        capture_output=True, text=True, timeout=8
    )
    if res.returncode != 0:
        return dict(ZONES_FALLBACK), None
    grid, rgb = [0.0] * (gw * gh), [0] * (gw * gh)
    buckets = {k: [] for k in ZONES_FALLBACK}
    for line in res.stdout.splitlines():
        m = re.match(r"^\s*(\d+),(\d+):\s*\((\d+),(\d+),(\d+)", line)
        if not m:
            continue
        gx, gy = int(m.group(1)), int(m.group(2))
        if gx >= gw or gy >= gh:
            continue
        r, g, b = (int(m.group(i)) for i in (3, 4, 5))
        lum = luma(r, g, b)
        rgb[gy * gw + gx] = r << 16 | g << 8 | b
        grid[gy * gw + gx] = round(lum, 4)
        x, y = gx * 12 // gw, gy * 8 // gh   # the coarse 12x8 zone layout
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
    zones = {k: round(sum(v) / len(v), 4) if v else 0.15 for k, v in buckets.items()}
    return zones, {"w": gw, "h": gh, "cells": grid, "rgb": rgb}


def main():
    args = sys.argv[1:]
    if not args:
        print(json.dumps({"ok": False, "zones": ZONES_FALLBACK}))
        return 2
    img = os.path.realpath(args[0])
    screen = (1920, 1080)
    if "--screen" in args:
        m = re.match(r"^(\d{2,5})x(\d{2,5})$", args[args.index("--screen") + 1] if args.index("--screen") + 1 < len(args) else "")
        if m and int(m.group(1)) > 0 and int(m.group(2)) > 0:
            screen = (int(m.group(1)), int(m.group(2)))
    key = f"{screen[0]}x{screen[1]}"
    cache_path = args[args.index("--cache") + 1] if "--cache" in args else os.path.join(
        os.path.expanduser("~"), ".cache", "chameleon", "wall-zones.json"
    )
    try:
        mtime = os.stat(img).st_mtime_ns
    except OSError:
        print(json.dumps({"ok": True, "cached": False, "zones": ZONES_FALLBACK}))
        return 0
    cache = load_cache(cache_path)
    ckey = img + "@" + key   # one entry per image per screen size: two monitors see different crops
    hit = cache.get(ckey)
    if (isinstance(hit, dict) and hit.get("mtime") == mtime and hit.get("v") == VERSION
            and isinstance(hit.get("zones"), dict)):
        print(json.dumps({"ok": True, "cached": True, "zones": hit["zones"], "grid": hit.get("grid")}))
        return 0
    zones, grid = compute_zones(img, screen)
    cache.pop(img, None)   # the v1 entry (no grid)
    cache[ckey] = {"mtime": mtime, "v": VERSION, "zones": zones, "grid": grid}
    try:
        save_cache(cache_path, cache)
    except OSError:
        pass
    print(json.dumps({"ok": True, "cached": False, "zones": zones, "grid": grid}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
