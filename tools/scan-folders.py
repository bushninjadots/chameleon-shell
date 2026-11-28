#!/usr/bin/env python3
import json
import os
import sys


def main():
    if len(sys.argv) < 2:
        print("[]")
        return
    try:
        cfg = json.loads(sys.argv[1])
    except Exception:
        print("[]")
        return

    out = []
    for item in cfg:
        raw = item if isinstance(item, str) else str(item.get("path", ""))
        ep = os.path.expanduser(raw)
        name = (item.get("name", "") if isinstance(item, dict) else "") or os.path.basename(ep.rstrip("/")) or raw
        exists = os.path.isdir(ep)
        rec = []
        if exists:
            try:
                items = []
                for de in os.scandir(ep):
                    if de.name.startswith("."):
                        continue
                    try:
                        mt = de.stat().st_mtime
                    except Exception:
                        mt = 0
                    items.append((mt, de.name, de.path, de.is_dir()))
                items.sort(key=lambda t: t[0], reverse=True)
                for _, nm, fp, isd in items[:8]:
                    rec.append({"name": nm, "path": fp, "isDir": isd})
            except Exception:
                pass
        out.append({"name": name, "path": raw, "expandedPath": ep, "exists": exists, "recent": rec})
    print(json.dumps(out))


if __name__ == "__main__":
    main()
