#!/usr/bin/env python3
"""Turn the compositor's current bindings into searchable shortcuts."""
import json
import subprocess

MODS = ((64, "SUPER"), (4, "CTRL"), (8, "ALT"), (1, "SHIFT"))


def clean(value):
    return " ".join(str(value or "").split())


def category_for(dispatcher):
    name = dispatcher.lower().removeprefix("hl.dispatcher(").rstrip(")")
    if name.startswith(("workspace", "movetoworkspace")):
        return "Workspaces"
    if name in ("killactive", "togglefloating", "fullscreen"):
        return "Windows"
    return "Apps" if name.startswith("exec") else "Shell"


def normalize(rows):
    seen, binds = set(), []
    for row in rows:
        if not isinstance(row, dict):
            continue
        key = clean(row.get("key"))
        arg = clean(row.get("arg"))
        if not key and row.get("keycode"):
            key = "code:" + str(row["keycode"])
        if not key and not arg:
            continue
        if not key:
            key = "Mouse" if row.get("mouse") else arg
        mask = int(row.get("modmask") or 0)
        mods = [name for bit, name in MODS if mask & bit]
        combo = " + ".join(mods + [key])
        dispatcher = clean(row.get("dispatcher"))
        desc = clean(row.get("description"))
        prefix, sep, body = desc.partition(":")
        category = prefix.strip().title() if sep and prefix.strip() else category_for(dispatcher)
        description = (body.strip() if sep else desc) or clean(dispatcher + " " + arg) or key
        if (combo, description) in seen:
            continue
        seen.add((combo, description))
        binds.append(dict(combo=combo, mods=mods, key=key, category=category,
                          description=description, dispatcher=dispatcher, arg=arg,
                          submap=clean(row.get("submap")), mouse=bool(row.get("mouse"))))
    return binds


def main():
    try:
        proc = subprocess.run(["hyprctl", "binds", "-j"], capture_output=True,
                              text=True, timeout=4, check=True)
        rows = json.loads(proc.stdout)
        if not isinstance(rows, list):
            raise ValueError("Invalid bindings")
        binds = normalize(rows)
        print(json.dumps(dict(ok=True, count=len(binds), binds=binds,
                              categories=sorted({b["category"] for b in binds}))))
    except (OSError, subprocess.SubprocessError, ValueError, TypeError):
        print(json.dumps(dict(ok=False, count=0, categories=[], binds=[],
                              error="Could not read Hyprland shortcuts.")))


if __name__ == "__main__":
    main()
