#!/usr/bin/env python3
"""Chameleon · tools/session-manager.py — save, list, restore, and delete Hyprland workspace sessions."""
import json, os, re, shutil, subprocess, sys, time


def state_path():
    d = os.environ.get("CHAMELEON_STATE_DIR") or os.path.join(os.path.expanduser("~"), ".local", "state", "chameleon")
    return os.path.join(d, "sessions.json")


def load_sessions():
    p = state_path()
    try:
        data = json.load(open(p))
        if isinstance(data, list):
            return data
        if isinstance(data, dict) and isinstance(data.get("sessions"), list):
            return data["sessions"]
    except (OSError, ValueError):
        pass
    return []


def save_sessions(items):
    p = state_path()
    os.makedirs(os.path.dirname(p), exist_ok=True)
    tmp = p + ".tmp"
    with open(tmp, "w") as f:
        json.dump({"version": 1, "sessions": items}, f, indent=2)
        f.write("\n")
    os.replace(tmp, p)


def slugify(name):
    s = re.sub(r"[^a-z0-9]+", "-", str(name or "").strip().lower()).strip("-")
    return s or ("session-" + str(int(time.time())))


def hypr_clients():
    if not shutil.which("hyprctl"):
        return []
    try:
        res = subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, text=True, timeout=4)
        if res.returncode == 0:
            data = json.loads(res.stdout)
            return data if isinstance(data, list) else []
    except (OSError, ValueError, subprocess.TimeoutExpired):
        pass
    return []


CLASS_CMD = {
    "zen": "zen-browser",
    "firefox": "firefox",
    "code": "code",
    "code-oss": "code",
    "codium": "codium",
    "dev.zed.zed": "zeditor",
    "kitty": "kitty",
    "alacritty": "alacritty",
    "herdr-app": "herdr-app",
    "spotify": "spotify",
}


def cmd_for_client(c):
    cls = str(c.get("class") or "").strip()
    low = cls.lower()
    if low in CLASS_CMD:
        return CLASS_CMD[low]
    return re.sub(r"[^a-z0-9._-]", "", low)


def cmd_list():
    print(json.dumps(load_sessions()))
    return 0


def cmd_save(name, profile):
    title = str(name or "").strip()
    if not title:
        print(json.dumps({"ok": False, "error": "empty session name"}))
        return 2
    clients = hypr_clients()
    by_ws = {}
    for c in clients:
        if not c or c.get("mapped") is False or c.get("hidden"):
            continue
        ws = (c.get("workspace") or {}).get("id", 0)
        if not isinstance(ws, int) or ws <= 0:
            continue
        cls = str(c.get("class") or "").strip()
        cmd = cmd_for_client(c)
        if not cmd:
            continue
        by_ws.setdefault(ws, []).append({
            "name": cls or cmd,
            "class": cls,
            "cmd": cmd,
            "floating": bool(c.get("floating")),
        })
    groups = [{"workspace": ws, "apps": apps} for ws, apps in sorted(by_ws.items())]
    sid = slugify(title)
    entry = {
        "id": sid,
        "name": title,
        "desc": "%d apps across %d workspaces" % (sum(len(g["apps"]) for g in groups), len(groups)),
        "profile": str(profile or "").strip(),
        "userSaved": True,
        "savedAt": int(time.time()),
        "groups": groups,
    }
    items = [s for s in load_sessions() if s.get("id") != sid]
    items.insert(0, entry)
    save_sessions(items)
    print(json.dumps({"ok": True, "session": entry}))
    return 0


def cmd_restore(sid):
    sess = next((s for s in load_sessions() if isinstance(s, dict) and s.get("id") == sid), None)
    if not sess:
        print(json.dumps({"ok": False, "error": "session not found"}))
        return 1
    groups = sess.get("groups")
    profile = sess.get("profile", "")
    if not isinstance(groups, list) or not isinstance(profile, str):
        print(json.dumps({"ok": False, "error": "invalid session"}))
        return 1
    running = {str(c.get("class") or "").lower() for c in hypr_clients()
               if isinstance(c, dict) and c.get("mapped") is not False}
    launched, skipped = [], []
    dispatcher = shutil.which("hyprctl")
    for group in groups:
        ws = group.get("workspace") if isinstance(group, dict) else None
        if type(ws) is not int or ws <= 0 or not isinstance(group.get("apps"), list):
            skipped.append("invalid workspace group")
            continue
        for app in group["apps"]:
            if not isinstance(app, dict) or not isinstance(app.get("class"), str):
                skipped.append("invalid app")
                continue
            cls = app["class"].strip().lower()
            cmd = app.get("cmd")
            # Saved sessions contain executable names only. Hyprland runs them as shell text.
            if not cls or not isinstance(cmd, str) or not re.fullmatch(r"[a-z0-9][a-z0-9._-]*", cmd) or cmd != cmd_for_client(app):
                skipped.append("invalid app command")
                continue
            exe = shutil.which(cmd)
            if cls in running or not dispatcher or not exe or not re.fullmatch(r"/[A-Za-z0-9_./+-]+", exe):
                skipped.append(cmd)
                continue
            try:
                # Lua dispatcher (hyprland.lua): the old "exec [workspace N silent] cmd" form is a syntax error there
                result = subprocess.run([dispatcher, "dispatch",
                                         f'hl.dsp.exec_cmd("{exe}", {{ workspace = "{ws} silent" }})'],
                                        capture_output=True, text=True, timeout=4)
            except (OSError, subprocess.TimeoutExpired):
                skipped.append(cmd)
                continue
            if result.returncode or result.stdout.startswith("error"):
                skipped.append(cmd)
                continue
            running.add(cls)
            launched.append(cmd)
    print(json.dumps({"ok": True, "launched": launched, "skipped": skipped, "profile": profile}))
    return 0


def cmd_delete(sid):
    items = load_sessions()
    next_items = [s for s in items if s.get("id") != sid]
    if len(next_items) == len(items):
        print(json.dumps({"ok": False, "error": "session not found"}))
        return 1
    save_sessions(next_items)
    print(json.dumps({"ok": True}))
    return 0


def main():
    args = sys.argv[1:]
    if not args or args[0] == "list":
        return cmd_list()
    if args[0] == "save" and len(args) >= 2:
        return cmd_save(args[1], args[2] if len(args) > 2 else "")
    if args[0] == "restore" and len(args) >= 2:
        return cmd_restore(args[1])
    if args[0] == "delete" and len(args) >= 2:
        return cmd_delete(args[1])
    print(json.dumps({"ok": False, "error": "usage: session-manager.py [list|save <name> [profile]|restore <id>|delete <id>]"}))
    return 2


if __name__ == "__main__":
    sys.exit(main())
