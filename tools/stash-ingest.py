#!/usr/bin/env python3
"""Move a file received by localgo into the Chameleon Stash."""
import json
import re
import subprocess
import sys
import time
from pathlib import Path

TOOL = Path(__file__).with_name("stash-box.py")


def add(items):
    result = subprocess.run(
        [sys.executable, str(TOOL), "add"],
        input=json.dumps(items),
        text=True,
        capture_output=True,
    )
    if result.returncode != 0:
        raise RuntimeError(result.stderr.strip() or "stash-box failed")
    payload = json.loads(result.stdout)
    if payload.get("errors"):
        raise RuntimeError("; ".join(payload["errors"]))
    return payload


def settled(path):
    try:
        return time.time() - path.stat().st_mtime >= 3
    except OSError:
        return False


def targets(args):
    for value in args:
        path = Path(value)
        if path.is_dir():
            yield from (child for child in path.rglob("*")
                        if child.is_file() and child.suffix != ".part" and settled(child))
        elif path.is_file() and path.suffix != ".part" and settled(path):
            yield path


def main():
    for path in targets(sys.argv[1:]):
        try:
            text_note = path.stem.startswith("clipboard") and path.suffix == ".txt"
            if text_note:
                text = path.read_text(errors="replace")
                kind = "url" if re.match(r"^(https?://|mailto:)\S+$", text.strip()) else "text"
                items = [{"kind": kind, "value": text}]
            else:
                items = [{"kind": "url", "value": path.as_uri()}]
            add(items)
            path.unlink()
        except (OSError, ValueError, RuntimeError) as error:
            print(f"stash-ingest: {path}: {error}", file=sys.stderr)


if __name__ == "__main__":
    main()
