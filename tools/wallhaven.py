#!/usr/bin/env python3
"""Wallhaven v1 API client & secure API-key state helper for Chameleon WallpaperSwitcher."""
import concurrent.futures
import json
import os
import re
import subprocess
import sys
import threading
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

STATE_FILE = Path.home() / ".local/state/chameleon/wallhaven.json"
WALL_DIR = Path.home() / "Pictures/Wallpapers"
CACHE_DIR = Path(os.environ.get("XDG_CACHE_HOME") or (Path.home() / ".cache")) / "chameleon/wallhaven-thumbs"
API_SEARCH = "https://wallhaven.cc/api/v1/search"
UA = "ChameleonShell/1.0"
ALLOWED_SORT = {"toplist", "date_added", "random", "views", "favorites", "relevance"}
EXT_RE = re.compile(r"\.(jpg|jpeg|png|webp)$", re.IGNORECASE)
ID_RE = re.compile(r"^[A-Za-z0-9]{4,16}$")
URL_RE = re.compile(r"^https://(?:w\.wallhaven\.cc|wallhaven\.cc)/.+$")
THUMB_RE = re.compile(r"^https://th\.wallhaven\.cc/(?:small|lg|orig)/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+\.(?:jpe?g|png|webp)$", re.IGNORECASE)


def cache_thumb(wid, url):
    """Download a Wallhaven preview thumbnail once into a local cache; return its file:// URL or ''."""
    if not ID_RE.fullmatch(wid or "") or not THUMB_RE.fullmatch(url or ""):
        return ""
    dst = CACHE_DIR / (wid + ".jpg")
    try:
        if dst.is_file() and dst.stat().st_size > 512:
            return dst.as_uri()
    except OSError:
        pass
    tmp = dst.with_name(".%s.%d.%d.tmp" % (wid, os.getpid(), threading.get_ident()))
    try:
        CACHE_DIR.mkdir(parents=True, exist_ok=True)
        req = urllib.request.Request(url, headers={"User-Agent": UA})
        with urllib.request.urlopen(req, timeout=3) as resp:
            data = resp.read(2 * 1024 * 1024)
        if len(data) < 512 or not data.startswith(b"\xff\xd8"):
            return ""
        tmp.write_bytes(data)
        tmp.replace(dst)
        return dst.as_uri()
    except Exception:
        try:
            tmp.unlink(missing_ok=True)
        except OSError:
            pass
        return ""


def load_state():
    defaults = {"apiKey": "", "sorting": "toplist", "purity": "100", "query": "", "categories": "111"}
    try:
        data = json.loads(STATE_FILE.read_text(encoding="utf-8"))
        if isinstance(data, dict):
            for k in defaults:
                if isinstance(data.get(k), str):
                    defaults[k] = data[k]
    except Exception:
        pass
    if defaults["sorting"] not in ALLOWED_SORT:
        defaults["sorting"] = "toplist"
    if not re.fullmatch(r"[01]{3}", defaults["purity"]) or defaults["purity"] == "000":
        defaults["purity"] = "100"
    if not re.fullmatch(r"[01]{3}", defaults["categories"]) or defaults["categories"] == "000":
        defaults["categories"] = "111"
    return defaults


def save_state(cfg):
    STATE_FILE.parent.mkdir(parents=True, exist_ok=True)
    tmp = STATE_FILE.with_name(f".wallhaven.tmp.{os.getpid()}")
    tmp.write_text(json.dumps(cfg, indent=2), encoding="utf-8")
    os.chmod(tmp, 0o600)
    tmp.replace(STATE_FILE)


def local_file_for(wid):
    for ext in ("jpg", "jpeg", "png", "webp"):
        p = WALL_DIR / f"wallhaven-{wid}.{ext}"
        if p.is_file() and p.stat().st_size > 1024:
            return str(p)
    return ""


def public_meta(cfg):
    return {
        "ok": True,
        "hasApiKey": bool(cfg["apiKey"]),
        "sorting": cfg["sorting"],
        "purity": cfg["purity"],
        "query": cfg["query"],
        "categories": cfg["categories"],
    }


def cmd_load():
    print(json.dumps(public_meta(load_state())))


def cmd_save_key():
    key = sys.stdin.readline().strip()
    cfg = load_state()
    cfg["apiKey"] = key
    if not key and cfg["purity"][2] == "1":
        p = cfg["purity"][:2] + "0"
        cfg["purity"] = p if p != "000" else "100"
    save_state(cfg)
    print(json.dumps(public_meta(cfg)))


def cmd_save_config(raw):
    cfg = load_state()
    try:
        patch = json.loads(raw) if raw else {}
    except Exception:
        print(json.dumps({"ok": False, "error": "Invalid config JSON"}))
        return 1
    if isinstance(patch.get("sorting"), str) and patch["sorting"] in ALLOWED_SORT:
        cfg["sorting"] = patch["sorting"]
    if isinstance(patch.get("purity"), str) and re.fullmatch(r"[01]{3}", patch["purity"]) and patch["purity"] != "000":
        cfg["purity"] = patch["purity"]
    if isinstance(patch.get("query"), str):
        cfg["query"] = patch["query"].strip()[:120]
    if isinstance(patch.get("categories"), str) and re.fullmatch(r"[01]{3}", patch["categories"]) and patch["categories"] != "000":
        cfg["categories"] = patch["categories"]
    save_state(cfg)
    print(json.dumps(public_meta(cfg)))
    return 0


def cmd_search(page_arg):
    cfg = load_state()
    try:
        page = max(1, int(page_arg))
    except Exception:
        page = 1
    if cfg["purity"][2] == "1" and not cfg["apiKey"]:
        print(json.dumps({"ok": False, "needsKey": True, "error": "API key required for NSFW"}))
        return 0
    params = {
        "categories": cfg["categories"],
        "purity": cfg["purity"],
        "sorting": cfg["sorting"],
        "page": str(page),
    }
    if cfg["sorting"] == "toplist":
        params["topRange"] = "1M"
    if cfg["query"]:
        params["q"] = cfg["query"]
    url = API_SEARCH + "?" + urllib.parse.urlencode(params)
    headers = {"User-Agent": UA, "Accept": "application/json"}
    if cfg["apiKey"]:
        headers["X-API-Key"] = cfg["apiKey"]
    req = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=14) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        msg = "Invalid Wallhaven API key" if e.code == 401 else (
            "Rate limited — wait a moment" if e.code == 429 else f"Wallhaven HTTP {e.code}"
        )
        print(json.dumps({"ok": False, "authError": e.code == 401, "error": msg}))
        return 0
    except Exception as e:
        print(json.dumps({"ok": False, "error": f"Network error: {e}"}))
        return 0

    meta = payload.get("meta") or {}
    items = []
    for row in payload.get("data") or []:
        wid = str(row.get("id") or "")
        path = str(row.get("path") or "")
        thumbs = row.get("thumbs") or {}
        small = str(thumbs.get("small") or "")
        large = str(thumbs.get("large") or "")
        original = str(thumbs.get("original") or "")
        thumb = large or small or original
        if not wid or not path or not thumb:
            continue
        items.append({
            "id": wid,
            "resolution": str(row.get("resolution") or ""),
            "purity": str(row.get("purity") or "sfw"),
            "url": str(row.get("url") or ""),
            "path": path,
            "thumb": thumb,
            "thumbs": {"small": small, "large": large, "original": original},
            "colors": list(row.get("colors") or [])[:5],
            "localPath": local_file_for(wid),
        })
    # Cache the page's previews locally in parallel so the shell never fetches remote thumbnails
    # one-by-one through QML's single pixmap thread. Failures keep the remote URL as fallback.
    if items:
        def fetch_preview(item):
            local = cache_thumb(item["id"], item["thumbs"].get("large") or item["thumbs"].get("small") or item["thumb"])
            if local:
                item["thumb"] = local
            return item
        with concurrent.futures.ThreadPoolExecutor(max_workers=min(16, len(items))) as pool:
            items = list(pool.map(fetch_preview, items))
    print(json.dumps({
        "ok": True,
        "page": int(meta.get("current_page") or page),
        "lastPage": int(meta.get("last_page") or page),
        "total": int(meta.get("total") or len(items)),
        "items": items,
    }))
    return 0


def cmd_download(wid, url):
    if not ID_RE.fullmatch(wid or "") or not URL_RE.fullmatch(url or ""):
        print(json.dumps({"ok": False, "error": "Invalid Wallhaven download target"}))
        return 1
    existing = local_file_for(wid)
    if existing:
        print(json.dumps({"ok": True, "path": existing, "cached": True}))
        return 0
    m = EXT_RE.search(urllib.parse.urlparse(url).path)
    ext = (m.group(1).lower() if m else "jpg")
    WALL_DIR.mkdir(parents=True, exist_ok=True)
    dst = WALL_DIR / f"wallhaven-{wid}.{ext}"
    tmp = WALL_DIR / f".wallhaven-{wid}.tmp.{os.getpid()}"
    cfg = load_state()
    headers = {"User-Agent": UA}
    if cfg["apiKey"]:
        headers["X-API-Key"] = cfg["apiKey"]
    req = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            data = resp.read()
        if len(data) < 1024:
            raise ValueError("Empty image response")
        tmp.write_bytes(data)
        ident = subprocess.run(["magick", "identify", "-format", "%m", str(tmp)], capture_output=True, text=True)
        if ident.returncode != 0:
            raise ValueError("Unsupported or corrupt image")
        tmp.replace(dst)
    except Exception as e:
        tmp.unlink(missing_ok=True)
        print(json.dumps({"ok": False, "error": f"Download failed: {e}"}))
        return 0
    print(json.dumps({"ok": True, "path": str(dst)}))
    return 0


def main():
    action = sys.argv[1] if len(sys.argv) > 1 else ""
    if action == "load":
        return cmd_load() or 0
    if action == "save-key":
        return cmd_save_key() or 0
    if action == "save-config":
        return cmd_save_config(sys.argv[2] if len(sys.argv) > 2 else "")
    if action == "search":
        return cmd_search(sys.argv[2] if len(sys.argv) > 2 else "1")
    if action == "download":
        return cmd_download(sys.argv[2] if len(sys.argv) > 2 else "", sys.argv[3] if len(sys.argv) > 3 else "")
    print(json.dumps({"ok": False, "error": f"Unknown action: {action}"}))
    return 2


if __name__ == "__main__":
    sys.exit(main())
