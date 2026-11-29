#!/usr/bin/env python3
"""Convert player artwork into a small PNG data URL without surfacing fetch failures."""
import base64
import os
import stat
import subprocess
import sys
from urllib.parse import unquote, urlsplit

MAX_BYTES = 8 * 1024 * 1024


def read_artwork(source):
    url = urlsplit(source)
    if url.scheme == "file" and url.netloc.lower() in ("", "localhost"):
        path = unquote(url.path, errors="strict")
        if not path.startswith("/"):
            return b""
        fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
        with os.fdopen(fd, "rb") as stream:
            info = os.fstat(stream.fileno())
            if stat.S_ISREG(info.st_mode) and info.st_size <= MAX_BYTES:
                return stream.read(MAX_BYTES + 1)
    if url.scheme in ("http", "https") and url.hostname:
        return subprocess.check_output([
            "curl", "-q", "--fail", "--silent", "--location", "--max-redirs", "3",
            "--proto", "=http,https", "--proto-redir", "=http,https",
            "--max-time", "4", "--max-filesize", str(MAX_BYTES), "--", source,
        ], stderr=subprocess.DEVNULL, timeout=5)
    return b""


def image_format(data):
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "png"
    if data.startswith(b"\xff\xd8\xff"):
        return "jpeg"
    if data[:6] in (b"GIF87a", b"GIF89a"):
        return "gif"
    if data.startswith(b"RIFF") and data[8:12] == b"WEBP":
        return "webp"
    return ""


def main(source):
    data = read_artwork(source)
    kind = image_format(data)
    if not kind or len(data) > MAX_BYTES:
        return
    png = subprocess.run([
        "magick", "-limit", "memory", "64MiB", "-limit", "map", "64MiB",
        "-limit", "disk", "0", f"{kind}:-[0]", "-auto-orient", "-thumbnail", "256x256>",
        "-strip", "png32:-",
    ], input=data, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=True, timeout=4).stdout
    print("data:image/png;base64," + base64.b64encode(png).decode("ascii"))


if __name__ == "__main__":
    try:
        main(sys.argv[1])
    except (OSError, ValueError, subprocess.SubprocessError):
        pass
