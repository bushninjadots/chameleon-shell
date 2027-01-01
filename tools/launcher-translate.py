#!/usr/bin/env python3
"""launcher-translate.py — Lightweight live translator for Chameleon Launcher."""
import importlib.util
import json
import os
import sys
import urllib.parse

_web_spec = importlib.util.spec_from_file_location("web", os.path.join(os.path.dirname(os.path.abspath(__file__)), "web.py"))
web = importlib.util.module_from_spec(_web_spec)
_web_spec.loader.exec_module(web)


def try_google(src: str, dst: str, text: str) -> dict | None:
    qs = urllib.parse.urlencode({"client": "gtx", "sl": src, "tl": dst, "dt": "t", "q": text})
    url = f"https://translate.googleapis.com/translate_a/single?{qs}"
    data = json.loads(web.read(url, {"User-Agent": "Mozilla/5.0"}, timeout=4.0).decode("utf-8"))
    parts = [seg[0] for seg in (data[0] or []) if seg and seg[0]]
    translated = "".join(parts).strip()
    if not translated:
        return None
    detected = data[2] if len(data) > 2 and isinstance(data[2], str) else src
    return {"ok": True, "translated": translated, "from": detected, "to": dst}


def try_mymemory(src: str, dst: str, text: str) -> dict | None:
    pair = f"{'en' if src == 'auto' else src}|{dst}"
    qs = urllib.parse.urlencode({"q": text, "langpair": pair})
    url = f"https://api.mymemory.translated.net/get?{qs}"
    data = json.loads(web.read(url, {"User-Agent": "Mozilla/5.0"}, timeout=4.0).decode("utf-8"))
    translated = str((data.get("responseData") or {}).get("translatedText") or "").strip()
    if not translated:
        return None
    return {"ok": True, "translated": translated, "from": src, "to": dst}


def main() -> int:
    src = sys.argv[1] if len(sys.argv) > 1 else "auto"
    dst = sys.argv[2] if len(sys.argv) > 2 else "en"
    text = sys.stdin.read().strip()
    if not text:
        print(json.dumps({"ok": False, "error": "Empty text"}))
        return 0
    providers = (try_google, try_mymemory) if sys.argv[3:] == ["--allow-mymemory"] else (try_google,)
    for fn in providers:
        try:
            res = fn(src, dst, text)
            if res:
                print(json.dumps(res))
                return 0
        except Exception:
            pass
    print(json.dumps({"ok": False, "error": "Offline or translation service unavailable"}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
