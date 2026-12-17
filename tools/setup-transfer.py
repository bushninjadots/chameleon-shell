#!/usr/bin/env python3
"""Transfer Chameleon settings through the running shell; never copy live state files."""
import argparse
import base64
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent.parent
LIMIT = 90000

def ipc(method, *args):
    result = subprocess.run(
        ["qs", "ipc", "-p", str(ROOT), "call", "chameleon-setup", method, *args],
        capture_output=True, text=True, timeout=20, check=True,
    )
    reply = result.stdout.strip()
    if reply.startswith("ERR:") or not reply:
        raise ValueError(reply or "No reply from running shell")
    return reply

def validate(data):
    if not isinstance(data, dict) or data.get("format") != "chameleon-setup" or data.get("version") != 1:
        raise ValueError("Invalid setup format")
    domains = data.get("domains")
    if not isinstance(domains, dict) or set(domains) != {"theme", "geometry", "layout", "hud", "hypr"}:
        raise ValueError("Setup must contain exactly five domains")
    if not all(isinstance(v, dict) for v in domains.values()):
        raise ValueError("Invalid settings domain")
    return data

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["export", "import"])
    parser.add_argument("file", type=Path)
    parser.add_argument("--apply", action="store_true", help="Confirm replacing the live settings on import")
    args = parser.parse_args()
    if args.action == "export":
        bundle = validate(json.loads(ipc("exportJson")))
        raw = json.dumps(bundle, ensure_ascii=False, indent=2, allow_nan=False) + "\n"
        if len(json.dumps(bundle, ensure_ascii=False, separators=(",", ":")).encode()) > LIMIT:
            raise ValueError("Setup exceeds supported transfer size")
        parent = args.file.parent.resolve()
        fd, tmp = tempfile.mkstemp(prefix=".chameleon-setup-", dir=parent)
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as fh:
                fh.write(raw)
            os.link(tmp, args.file)  # Atomic no-overwrite publication.
        finally:
            os.unlink(tmp)
        print(f"Exported {args.file}. Review private paths and preferences before sharing.")
    else:
        if not args.apply:
            parser.error("Import replaces five live settings domains; pass --apply to confirm.")
        if args.file.stat().st_size > 512000:
            raise ValueError("Setup file too large")
        bundle = validate(json.loads(args.file.read_text(encoding="utf-8")))
        raw = json.dumps(bundle, ensure_ascii=False, separators=(",", ":"), allow_nan=False)
        if len(raw.encode()) > LIMIT:
            raise ValueError("Setup exceeds IPC size limit")
        reply = ipc("importB64", base64.b64encode(raw.encode("utf-8")).decode("ascii"))
        if not reply.startswith("OK:"):
            raise ValueError(reply)
        print(reply)

if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError) as err:
        print(f"Setup transfer failed: {err}", file=sys.stderr)
        sys.exit(1)
