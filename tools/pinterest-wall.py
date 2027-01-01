#!/usr/bin/env python3
"""Download the highest-resolution image behind a Pinterest pin."""
import argparse
import html
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

try:
    import requests
except ImportError:
    sys.exit("pinterest-wall: python-requests is not installed")

UA = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36"
IMAGE_HOST = "i.pinimg.com"
MOST = 120 * 1024 * 1024      # bytes of one picture


def page_image_url(url):
    response = requests.get(url, headers={"User-Agent": UA}, timeout=25)
    response.raise_for_status()
    text = html.unescape(response.text)
    patterns = [
        r'<meta[^>]+(?:property|name)=["\']og:image["\'][^>]+content=["\']([^"\']+)',
        r'<meta[^>]+content=["\']([^"\']+)["\'][^>]+(?:property|name)=["\']og:image["\']',
        r'<meta[^>]+(?:property|name)=["\']twitter:image["\'][^>]+content=["\']([^"\']+)',
        r'"image"\s*:\s*"(https://i\.pinimg\.com/[^"]+)"',
    ]
    for pattern in patterns:
        match = re.search(pattern, text, re.I)
        if match:
            return match.group(1).replace("\\u002F", "/").replace("\\/", "/")
    return ""


def candidates(url):
    found = []
    for value in (url, page_image_url(url) if IMAGE_HOST not in url else ""):
        value = re.sub(r"^http://", "https://", value)
        if not value.startswith("https://"):
            continue
        clean = value.split("?")[0]
        for size in ("originals", "1200x", "736x"):
            candidate = re.sub(r"(https://i\.pinimg\.com/)[^/]+/", rf"\g<1>{size}/", clean)
            if candidate not in found:
                found.append(candidate)
    return found


def dimensions(path):
    try:
        out = subprocess.check_output(["identify", "-format", "%w %h", str(path)], text=True, timeout=10)
        width, height = out.split()
        return int(width), int(height)
    except (OSError, ValueError, subprocess.SubprocessError):
        return 0, 0


def extension(content_type, url):
    if "png" in content_type or url.lower().endswith(".png"):
        return ".png"
    if "webp" in content_type or url.lower().endswith(".webp"):
        return ".webp"
    return ".jpg"


def unique_path(directory, stem, suffix):
    path = directory / (stem + suffix)
    index = 1
    while path.exists():
        path = directory / f"{stem}-{index}{suffix}"
        index += 1
    return path


def main():
    parser = argparse.ArgumentParser(description="Download the largest Pinterest image that fits a minimum size.")
    parser.add_argument("url", help="Pinterest pin URL or i.pinimg.com image URL")
    parser.add_argument("--dir", default=str(Path.home() / "Pictures/Wallpapers"), help="download directory")
    parser.add_argument("--min-width", type=int, default=1920)
    parser.add_argument("--min-height", type=int, default=1080)
    parser.add_argument("--dry-run", action="store_true", help="check only, do not save")
    args = parser.parse_args()

    directory = Path(args.dir).expanduser()
    best = (0, 0, "")
    pin_id = re.search(r"/pin/(?:[^/]*-)?(\d+)", args.url)
    stem = f"pin-{pin_id.group(1)}" if pin_id else "pin-wallpaper"

    for url in candidates(args.url):
        try:
            response = requests.get(url, headers={"User-Agent": UA}, timeout=30, stream=True)
            if response.status_code != 200 or "image" not in response.headers.get("content-type", ""):
                continue
            with tempfile.NamedTemporaryFile(delete=False) as handle:
                temporary = Path(handle.name)
                for chunk in response.iter_content(1024 * 64):
                    handle.write(chunk)
                    if handle.tell() > MOST:
                        break
            if temporary.stat().st_size > MOST:
                temporary.unlink()
                continue
            width, height = dimensions(temporary)
            if width * height > best[0] * best[1]:
                best = (width, height, url)
            if width >= args.min_width and height >= args.min_height:
                if args.dry_run:
                    print(f"{url} -> {width}x{height} (dry run)")
                    temporary.unlink()
                    return 0
                directory.mkdir(parents=True, exist_ok=True)
                target = unique_path(directory, stem, extension(response.headers.get("content-type", ""), url))
                temporary.replace(target)
                print(f"saved {target} ({width}x{height})")
                return 0
            temporary.unlink()
        except (OSError, requests.RequestException):
            continue

    if best[2]:
        print(f"no image met {args.min_width}x{args.min_height}; best was {best[0]}x{best[1]} at {best[2]}", file=sys.stderr)
    else:
        print("no Pinterest image found", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
