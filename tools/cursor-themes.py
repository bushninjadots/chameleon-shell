#!/usr/bin/env python3
"""Chameleon · tools/cursor-themes.py — the pointer themes on this computer, as JSON: [{"id": folder, "name": shown}].
Looks where Hyprland and the apps look: ~/.icons and icons/ of the data folders. Reads only. Used by services/PointerService.qml."""
import json
import os
import re
from pathlib import Path


def roots():
    home = Path.home()
    data = os.environ.get("XDG_DATA_HOME") or str(home / ".local/share")
    dirs = (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    return [home / ".icons", Path(data) / "icons", *(Path(d) / "icons" for d in dirs if d)]


def name_of(folder):
    for file, pattern in (("index.theme", r"^Name\s*=\s*(.+)$"), ("cursor.theme", r"^Name\s*=\s*(.+)$"), ("manifest.hl", r"^\s*name\s*=\s*(.+)$")):
        try:
            found = re.search(pattern, (folder / file).read_text(errors="replace")[:65536], re.M)
        except OSError:
            continue
        if found:
            return found.group(1).strip()[:64]
    return folder.name


def main():
    themes = {}
    for root in roots():
        try:
            folders = sorted(root.iterdir())
        except OSError:
            continue
        for folder in folders:
            # what the settings keep (StateValidator.js): a plain folder name
            if folder.name in themes or folder.name == "default" or not re.fullmatch(r"[\w .+()-]{1,64}", folder.name) or folder.name.startswith("-"):
                continue
            if (folder / "cursors").is_dir() or (folder / "manifest.hl").is_file():
                themes[folder.name] = name_of(folder)
    print(json.dumps([{"id": k, "name": v} for k, v in sorted(themes.items(), key=lambda t: t[1].lower())][:60]))


if __name__ == "__main__":
    main()
