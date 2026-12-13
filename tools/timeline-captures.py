#!/usr/bin/env python3
"""Chameleon · tools/timeline-captures.py — list recent screenshots & recordings for Unified Timeline."""
import json, os, sys

EXTS = (".png", ".jpg", ".jpeg", ".webp", ".mp4", ".mkv", ".webm")
VIDEO_EXTS = (".mp4", ".mkv", ".webm")


def scan_dirs():
    home = os.path.expanduser("~")
    pics = os.environ.get("XDG_PICTURES_DIR") or os.path.join(home, "Pictures")
    vids = os.environ.get("XDG_VIDEOS_DIR") or os.path.join(home, "Videos")
    return [
        os.path.join(pics, "Screenshots"),
        os.path.join(vids, "Recordings"),
        os.path.join(pics, "Captures"),
    ]


def main():
    items = []
    seen = set()
    for d in scan_dirs():
        if not os.path.isdir(d):
            continue
        try:
            with os.scandir(d) as it:
                for entry in it:
                    if not entry.is_file():
                        continue
                    low = entry.name.lower()
                    if not low.endswith(EXTS):
                        continue
                    if entry.path in seen:
                        continue
                    seen.add(entry.path)
                    st = entry.stat()
                    items.append({
                        "path": entry.path,
                        "name": entry.name,
                        "kind": "rec" if low.endswith(VIDEO_EXTS) else "shot",
                        "tsMs": int(st.st_mtime * 1000)
                    })
        except OSError:
            pass
    items.sort(key=lambda x: x["tsMs"], reverse=True)
    print(json.dumps(items[:30]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
