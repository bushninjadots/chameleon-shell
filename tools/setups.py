#!/usr/bin/env python3
"""setups.py ID | list — opens a workspace setup from ~/.config/hypr/setups.json (modules/SetupsPanel.qml, the Command Deck).

  {"setups": [{"id": "code", "name": "Code", "desc": "Editor and terminal", "modes": ["focus"], "groups": [
     {"apps": [{"name": "Editor", "cmd": "zeditor", "match": {"class": "zed"}}, {"name": "Terminal", "cmd": "kitty"}]},
     {"special": "magic", "apps": [{"name": "Music", "cmd": "spotify", "match": {"class": "spotify"}}]}]}]}

Each setup has "groups": the first is the main workspace (where you end up), the rest go to the next
free workspaces in order, and a group with "special" goes to that scratchpad. Within a group the apps
are placed in order (dwindle: 1st left, 2nd right, 3rd under the 2nd).

Reuse: an app with "match" ({"class": regex, "title": regex}) that is already open is MOVED to its
place instead of opening another one ("all": true moves every matching window, e.g. Steam's). Apps
without "match" always open a new one. "modes": game | focus | pomodoro: ~/.config/hypr/backends has
game-mode.sh, focus-mode.sh or timer.sh for it, else the shell's Gaming or Focus profile goes on.

Free workspaces = 1-9 that are empty once the windows this setup is going to move are taken out
(those are parked in a hidden special workspace first, so they re-enter the tiling in order).
While it runs, dwindle always splits right/down (force_split 2) and each window gets focus so the next
one splits from it; the user's force_split is restored at the end.
Without a setups.json, list prints []. SETUP_DRY=1 setups.py ID only prints the plan.
"""
import json
import os
import re
import subprocess
import sys
import time

HOME = os.path.expanduser("~")
CFG = f"{HOME}/.config/hypr/setups.json"
W = f"{HOME}/.config/hypr/backends"
SHELL = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))


def hypr(*args):
    return subprocess.run(["hyprctl", *args], capture_output=True, text=True).stdout


def clients():
    try:
        return json.loads(hypr("clients", "-j"))
    except json.JSONDecodeError:
        return []


def disp(lua):
    hypr("dispatch", lua)


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def matches(c, m):
    return (re.search(m.get("class", ".*"), c.get("class", ""), re.I) is not None
            and re.search(m.get("title", ".*"), c.get("title", ""), re.I) is not None)


def ws_target(g):
    return f"special:{g['special']}" if g.get("special") else None


def profile(mode):
    """The shell's own profile, for a computer without a script for this mode."""
    subprocess.run(["qs", "ipc", "-p", SHELL, "call", "context", "set", "gaming" if mode == "game" else "focus"], capture_output=True)


def main():
    if not os.path.exists(CFG):
        if sys.argv[1:] == ["list"]:
            print("[]")
            return
        sys.exit("No setups yet: ~/.config/hypr/setups.json")
    with open(CFG) as f:
        setups = json.load(f)["setups"]
    if len(sys.argv) > 1 and sys.argv[1] == "list":
        print(json.dumps(setups))
        return
    sid = sys.argv[1] if len(sys.argv) > 1 else ""
    setup = next((s for s in setups if s["id"] == sid), None)
    if not setup:
        sys.exit(f"No such setup: {sid}")

    # 1. which open windows are used again (each only once)
    cl = clients()
    claimed = set()
    plan = []   # [(group, [(app, [addresses])])]
    for g in setup["groups"]:
        items = []
        for app in g["apps"]:
            found = []
            if app.get("match"):
                for c in cl:
                    if c["address"] not in claimed and matches(c, app["match"]):
                        found.append(c["address"]); claimed.add(c["address"])
                        if not app.get("all"):
                            break
            items.append((app, found))
        plan.append((g, items))

    # 2. free workspaces, not counting the windows that are going to move
    busy = {c["workspace"].get("id", -1) for c in cl if c["address"] not in claimed and c["workspace"].get("id", -1) > 0}
    free = [n for n in range(1, 10) if n not in busy]
    normal = [g for g, _ in plan if not g.get("special")]
    if len(free) < len(normal):
        subprocess.run(["notify-send", "-a", "Setups", "Not enough free workspaces",
                        f"{setup['name']} needs {len(normal)}, there are {len(free)}"])
        sys.exit(1)
    target = {}
    for g in normal:
        target[id(g)] = str(free.pop(0))

    if os.environ.get("SETUP_DRY"):
        for g, items in plan:
            print(ws_target(g) or target[id(g)], [(a["name"], f) for a, f in items])
        return
    try:
        old_split = json.loads(hypr("getoption", "dwindle:force_split", "-j")).get("int", 0)
    except json.JSONDecodeError:
        old_split = 0
    hypr("eval", "hl.config({ dwindle = { force_split = 2 } })")
    try:
        # park the windows that are used again in a hidden special workspace first: even those already on
        # their target workspace then enter the tiling again in order
        for g, items in plan:
            if g.get("special"):
                continue
            for _, found in items:
                for a in found:
                    disp(f'hl.dsp.window.move({{workspace="special:setuphold", follow=false, window="address:{a}"}})')
        # 3. group by group; normal workspaces are visited so that the tiling comes out in order
        for g, items in plan:
            ws = ws_target(g) or target[id(g)]
            special = ws.startswith("special:")
            if not special:
                disp(f"hl.dsp.focus({{workspace={ws}}})")
            for app, found in items:
                if found:
                    for a in found:
                        disp(f'hl.dsp.window.move({{workspace="{ws}", follow=false, window="address:{a}"}})')
                    if not special:
                        disp(f'hl.dsp.focus({{window="address:{found[-1]}"}})')
                    time.sleep(0.15)
                    continue
                before = {c["address"] for c in clients()}
                disp(f'hl.dsp.exec_cmd({lua_str(app["cmd"])}, {{ workspace = "{ws} silent" }})')
                # wait for its window before the next one (Steam and Spotify take a while)
                limit = 25 if re.match(r"(steam|spotify)", app["cmd"]) else 10
                t0 = time.time()
                new = None
                while time.time() - t0 < limit:
                    now = [c for c in clients() if c["address"] not in before]
                    if now:
                        new = now[0]["address"]; break
                    time.sleep(0.1)
                if new and not special:
                    disp(f'hl.dsp.focus({{window="address:{new}"}})')
        # 4. end on the main workspace
        main_ws = target[id(normal[0])] if normal else None
        if main_ws:
            disp(f"hl.dsp.focus({{workspace={main_ws}}})")
    finally:
        hypr("eval", f"hl.config({{ dwindle = {{ force_split = {old_split} }} }})")

    # 5. modes
    for m in setup.get("modes", []):
        script = {"game": "game-mode.sh", "focus": "focus-mode.sh", "pomodoro": "timer.sh"}.get(m)
        if not script:
            continue
        if not os.access(f"{W}/{script}", os.X_OK):
            profile(m)
        elif m == "game":
            if subprocess.run([f"{W}/game-mode.sh", "status"], capture_output=True, text=True).stdout.strip() != "on":
                subprocess.run([f"{W}/game-mode.sh", "on"])
        else:
            st = subprocess.run([f"{W}/{script}", "status"], capture_output=True, text=True).stdout
            try:
                active = json.loads(st).get("active")
            except json.JSONDecodeError:
                active = False
            if not active:
                subprocess.run([f"{W}/{script}", "on" if m == "focus" else "pomodoro"])


if __name__ == "__main__":
    main()
