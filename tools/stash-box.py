#!/usr/bin/env python3
"""Store dropped files and snippets as private, independently committed entries."""
import base64
import json
import mimetypes
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import time
from urllib.parse import unquote, urlsplit
from uuid import uuid4

DATA = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share").expanduser().absolute()
STORE = DATA / "chameleon/stash"
IMAGES = {"image/png": ".png", "image/jpeg": ".jpg", "image/webp": ".webp", "image/gif": ".gif"}


def entries():
    result = []
    for path in STORE.glob("*/item.json"):
        try:
            item = json.loads(path.read_text())
            if item["id"] == path.parent.name:
                result.append(item)
        except (OSError, ValueError, KeyError, TypeError):
            continue
    return sorted(result, key=lambda item: item["created"], reverse=True)


def save(kind, name, value=None, source=None, image=None):
    key = uuid4().hex
    target = STORE / key
    with tempfile.TemporaryDirectory(prefix=".incoming-", dir=STORE) as temporary:
        stage = Path(temporary)
        if source is not None or image is not None:
            content = stage / "content"
            content.mkdir()
            payload = content / name
            if source is not None:
                fd = os.open(source, os.O_RDONLY | os.O_NONBLOCK)
                with os.fdopen(fd, "rb") as stream:
                    if not stat.S_ISREG(os.fstat(stream.fileno()).st_mode):
                        raise ValueError(f"{name} is not a regular file")
                    with payload.open("wb") as out:
                        shutil.copyfileobj(stream, out)
            else:
                payload.write_bytes(image)
            value = (target / "content" / name).as_uri()
        item = {"id": key, "kind": kind, "name": name, "value": value,
                "mime": mimetypes.guess_type(name)[0] or "", "created": time.time()}
        (stage / "item.json").write_text(json.dumps(item))
        stage.rename(target)
    return item


def add(items, saved=None):
    count = 0
    errors = []
    for item in items:
        try:
            kind, value = item["kind"], item["value"]
            if kind == "url":
                url = urlsplit(value)
                if url.scheme == "file" and url.netloc in ("", "localhost"):
                    source = Path(unquote(url.path))
                    if source.is_dir():
                        raise ValueError(f"{source.name or value} is a folder. The Stash takes files, links and text.")
                    if not source.is_file():
                        raise ValueError(f"{source.name or value} is not a regular file")
                    receipt = save("file", source.name, source=source)
                elif url.scheme in ("https", "http", "mailto"):
                    receipt = save("link", value, value=value)
                else:
                    raise ValueError("This link type is unsupported")
            elif kind in IMAGES:
                data = base64.b64decode(value, validate=True)
                if not data or len(data) > 20 * 1024 * 1024:
                    raise ValueError("Dropped image must be between 1 byte and 20 MB")
                receipt = save("file", "Dropped image" + IMAGES[kind], image=data)
            elif kind == "text" and value.strip():
                receipt = save("text", value.strip().splitlines()[0][:100], value=value)
            else:
                raise ValueError("Nothing to save")
            if saved is not None:
                saved.append(receipt)
            count += 1
        except (OSError, ValueError, KeyError, TypeError) as error:
            errors.append(str(error))
    return count, errors


def paste(saved=None):
    def read(*args):
        return subprocess.check_output(["wl-paste", "--no-newline", *args], timeout=10)
    formats = read("--list-types").decode().splitlines()
    if "text/uri-list" in formats:
        return add([{"kind": "url", "value": line} for line in
                    read("--type", "text/uri-list").decode().splitlines()
                    if line and not line.startswith("#")], saved)
    for mime, extension in IMAGES.items():
        if mime in formats:
            receipt = save("file", "Clipboard image" + extension, image=read("--type", mime))
            if saved is not None:
                saved.append(receipt)
            return 1, []
    value = read("--type", "text").decode()
    url = urlsplit(value.strip()) if not any(c.isspace() for c in value.strip()) else None
    return add([{"kind": "url" if url and url.scheme in ("https", "http", "mailto") else "text",
                 "value": value.strip() if url and url.scheme in ("https", "http", "mailto") else value}], saved)


def main():
    STORE.mkdir(mode=0o700, parents=True, exist_ok=True)
    count, errors, saved = 0, [], []
    try:
        action = sys.argv[1]
        if action == "add":
            count, errors = add(json.load(sys.stdin), saved)
        elif action == "paste":
            count, errors = paste(saved)
        elif action == "remove":
            key = sys.argv[2]
            if len(key) != 32 or any(c not in "0123456789abcdef" for c in key):
                raise ValueError("Invalid stash item")
            shutil.rmtree(STORE / key)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        errors = [str(error)]
    print(json.dumps({"saved": saved, "items": entries(), "count": count, "errors": errors}))


if __name__ == "__main__":
    main()
