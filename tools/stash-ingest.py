#!/usr/bin/env python3
"""Import completed localgo transfers into the Chameleon Stash.

localgo appends a history line only after a transfer finishes. Reading that history
avoids importing a file while it is still being written; the old mtime heuristic
could copy a partial large file and then delete the source.
"""
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

TOOL = Path(__file__).with_name("stash-box.py")
DATA = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
STATE = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "chameleon/stash-ingest.json"
HISTORY = Path(os.environ.get("LOCALGO_HISTORY") or DATA / "localgo/history.jsonl")


def load_state():
    try:
        return json.loads(STATE.read_text())
    except (OSError, ValueError):
        return {}


def save_state(state):
    try:
        STATE.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile("w", dir=STATE.parent, delete=False) as handle:
            json.dump(state, handle)
            temporary = Path(handle.name)
        temporary.replace(STATE)
    except OSError as error:
        print(f"stash-ingest: state: {error}", file=sys.stderr)


def inside(path, root):
    try:
        path.relative_to(root)
        return True
    except ValueError:
        return False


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


def copied_size(payload):
    items = payload.get("items") or []
    value = items[0].get("value", "") if items else ""
    if not value.startswith("file://"):
        return None
    try:
        return Path(value[7:]).stat().st_size
    except OSError:
        return None


def main():
    staging = Path(sys.argv[1] if len(sys.argv) > 1 else DATA / "chameleon/stash-incoming").expanduser().resolve()
    state = load_state()
    if not HISTORY.is_file():
        return
    changed = False
    for line in HISTORY.read_text(errors="replace").splitlines():
        try:
            entry = json.loads(line)
        except ValueError:
            continue
        status = entry.get("status")
        if status not in ("received", "clipboard"):
            continue
        path = Path(entry.get("file_path") or "").expanduser()
        try:
            path = path.resolve()
        except OSError:
            continue
        if not inside(path, staging):
            continue
        key = f"{entry.get('timestamp', '')}|{path}"
        if state.get(key):
            continue
        if not path.is_file():
            state[key] = True
            changed = True
            continue
        try:
            if status == "clipboard":
                text = path.read_text(errors="replace")
                if not text.strip():
                    path.unlink()
                    state[key] = True
                    changed = True
                    continue
                kind = "url" if re.match(r"^(https?://|mailto:)\S+$", text.strip(), re.I) else "text"
                items = [{"kind": kind, "value": text}]
            else:
                items = [{"kind": "url", "value": path.as_uri()}]
            payload = add(items)
            if status == "received":
                expected = int(entry.get("file_size") or -1)
                actual = copied_size(payload)
                if expected >= 0 and actual is not None and actual != expected:
                    raise RuntimeError(f"size mismatch ({actual} != {expected})")
            state[key] = True
            changed = True
            try:
                path.unlink()
            except OSError as error:
                print(f"stash-ingest: unlink {path}: {error}", file=sys.stderr)
        except (OSError, ValueError, RuntimeError) as error:
            print(f"stash-ingest: {path}: {error}", file=sys.stderr)
    if changed:
        save_state(state)


if __name__ == "__main__":
    main()
