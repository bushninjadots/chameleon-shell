#!/usr/bin/env python3
"""Chameleon · tools/deck-suggest.py FIELD PREFIX SHELLDIR — suggestions for one <field> of a Command Deck row.
Prints one JSON list (at most 8 strings) on stdout; an empty list when the field has none.
  paths (file, path, dir, input, output, img1, img2): complete PREFIX on disk (~ allowed), folders first, no dotfiles
    unless PREFIX's last part starts with "."
  package: installed packages (pacman -Qq) starting with PREFIX
  name: shell presets (SHELLDIR/presets/*.json)
  tab, state, kind, layout (make-panels.sh), view (Control Center pages): fixed choices
"""
import json
import os
import subprocess
import sys

PATHS = {"file", "path", "dir", "input", "output", "img1", "img2"}
FIXED = {"tab": ["KEYS", "TOOLS", "COMMANDS", "HISTORY"], "state": ["on", "off", "toggle"], "kind": ["volume", "brightness"],
         "layout": ["mosaic", "feature", "strips", "shards", "slice", "portal", "rails", "glitch", "editorial", "diamond", "prism"],
         "view": ["home", "wifi", "bt", "audio", "agenda", "power", "media"]}
LIMIT = 8
FIXED_LIMIT = 12


def paths(prefix, dirs_only):
    raw = prefix or "~/"
    full = os.path.expanduser(raw)
    base, part = os.path.split(full)
    base = base or "."
    try:
        names = sorted(os.listdir(base), key=str.lower)
    except OSError:
        return []
    shown_base = raw[: len(raw) - len(part)]
    out = []
    for n in names:
        if not n.startswith(part) or (n.startswith(".") and not part.startswith(".")):
            continue
        is_dir = os.path.isdir(os.path.join(base, n))
        if dirs_only and not is_dir:
            continue
        out.append((not is_dir, shown_base + n + ("/" if is_dir else "")))
    return [p for _, p in sorted(out)][:LIMIT]


def packages(prefix):
    try:
        res = subprocess.run(["pacman", "-Qq"], capture_output=True, text=True, timeout=3)
    except (OSError, subprocess.SubprocessError):
        return []
    return [p for p in res.stdout.split() if p.startswith(prefix)][:LIMIT]


def presets(prefix, shell_dir):
    try:
        names = sorted(n[:-5] for n in os.listdir(os.path.join(shell_dir, "presets")) if n.endswith(".json"))
    except OSError:
        return []
    return [n for n in names if n.lower().startswith(prefix.lower())][:LIMIT]


def main():
    field = sys.argv[1] if len(sys.argv) > 1 else ""
    prefix = sys.argv[2] if len(sys.argv) > 2 else ""
    shell_dir = sys.argv[3] if len(sys.argv) > 3 else ""
    if field in PATHS:
        out = paths(prefix, field == "dir")
    elif field == "package":
        out = packages(prefix)
    elif field == "name":
        out = presets(prefix, shell_dir)
    elif field in FIXED:
        out = [v for v in FIXED[field] if v.lower().startswith(prefix.lower())][:FIXED_LIMIT]
    else:
        out = []
    print(json.dumps(out))


if __name__ == "__main__":
    main()
