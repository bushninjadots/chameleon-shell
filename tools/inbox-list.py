#!/usr/bin/env python3
"""List received LocalSend files for the Chameleon INBOX module."""
import json
import os
import sys
from pathlib import Path

root = Path(sys.argv[1]).expanduser() if len(sys.argv) > 1 else Path.home() / "Downloads/LocalSend"
items = []
try:
    if root.is_dir():
        files = [p for p in root.rglob("*") if p.is_file() and not p.name.endswith(".part")]
        files.sort(key=lambda p: p.stat().st_mtime, reverse=True)
        for path in files[:60]:
            try:
                st = path.stat()
            except OSError:
                continue
            items.append({
                "name": path.name,
                "path": str(path),
                "uri": path.as_uri(),
                "relative": str(path.relative_to(root)),
                "size": st.st_size,
                "mtime": st.st_mtime,
            })
    print(json.dumps({"count": len(items), "root": str(root), "items": items}))
except OSError as error:
    print(json.dumps({"count": 0, "root": str(root), "items": [], "error": str(error)}))
