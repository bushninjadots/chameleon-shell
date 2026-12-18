#!/usr/bin/env python3
"""Import completed localgo transfers into the Chameleon Stash.

localgo appends a history line only after a transfer finishes. Reading that history
avoids importing a file while it is still being written; the old mtime heuristic
could copy a partial large file and then delete the source.
"""
import fcntl
import filecmp
import hashlib
import json
from urllib.parse import unquote, urlsplit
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
    saved = payload.get("saved", [])
    if len(saved) != 1:
        raise RuntimeError("no unique stash receipt")
    return saved[0]


def import_claim(path, status, entry):
    if path.is_symlink() or not path.is_file():
        raise RuntimeError("invalid claimed source")
    before = path.stat()
    if status == "clipboard":
        text = path.read_bytes().decode()
        kind = "url" if re.match(r"^(https?://|mailto:)\S+$", text, re.I) else "text"
        if not text.strip() or add([{"kind": kind, "value": text}]).get("value") != text:
            raise RuntimeError("clipboard copy not verified")
    else:
        expected = entry.get("file_size")
        if expected is not None and int(expected) != before.st_size:
            raise RuntimeError("unexpected source size")
        saved = add([{"kind": "url", "value": path.as_uri()}])
        url = urlsplit(saved.get("value", ""))
        copy = Path(unquote(url.path))
        if (url.scheme != "file" or not copy.is_file() or path.samefile(copy)
                or not filecmp.cmp(path, copy, shallow=False)):
            raise RuntimeError("stash copy not verified")
    after = path.lstat()
    if not os.path.samestat(before, after) or before.st_ctime_ns != after.st_ctime_ns:
        raise RuntimeError("claimed source changed")


def main():
    staging = Path(sys.argv[1] if len(sys.argv) > 1 else DATA / "chameleon/stash-incoming").expanduser().resolve()
    if not staging.is_dir():
        return
    fd = os.open(staging, os.O_DIRECTORY)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX)
        ingest(staging)
    finally:
        os.close(fd)


def ingest(staging):
    state = load_state()
    if not HISTORY.is_file():
        return
    changed = False
    for line in HISTORY.read_text(errors="replace").splitlines():
        try:
            entry = json.loads(line)
        except ValueError:
            continue
        if not isinstance(entry, dict) or not isinstance(entry.get("file_path"), str):
            continue
        status = entry.get("status")
        if status not in ("received", "clipboard"):
            continue
        path = Path(entry.get("file_path") or "").expanduser()
        try:
            if path.is_symlink():
                continue
            path = path.resolve()
        except OSError:
            continue
        if not inside(path, staging):
            continue
        key = f"{entry.get('timestamp', '')}|{path}"
        if state.get(key):
            continue
        # Keep the original basename. A crash or failed verification leaves a
        # retryable private claim, never a reason to unlink a new arrival.
        folder = staging / (".claim-" + hashlib.sha256(key.encode()).hexdigest())
        claimed = folder / path.name
        try:
            if folder.is_symlink() or any(part.startswith(".claim-") for part in path.relative_to(staging).parts):
                continue
            if not claimed.exists():
                if not path.is_file():
                    continue
                folder.mkdir(mode=0o700, exist_ok=True)
                path.rename(claimed)
            import_claim(claimed, status, entry)
            claimed.unlink()
            state[key] = True
            changed = True
            folder.rmdir()
        except (OSError, ValueError, TypeError, RuntimeError) as error:
            print(f"stash-ingest: {claimed}: {error}", file=sys.stderr)
    if changed:
        save_state(state)


if __name__ == "__main__":
    main()
