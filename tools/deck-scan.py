#!/usr/bin/env python3
"""Chameleon · tools/deck-scan.py SHELL_DIR — Command Deck discovery.

Prints one JSON array of deck items on stdout. Sources: Hyprland binds (always fresh), curated sets
(services/deck/curated/*.json, the explanation layer), executables on $PATH, ~/.local/bin and ~/.cargo/bin,
Chameleon tools/, fish functions + abbreviations, zsh aliases, Chameleon IPC and presets.
The slow half (everything but keys) is cached in ~/.cache/chameleon/deck.json and rebuilt only when a
PATH directory, an rc file or a curated set changes. Every subprocess is an argument list with a timeout.
"""
import json
import os
import re
import subprocess
import sys

SHELL = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(__file__)))
HOME = os.path.expanduser("~")
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME", HOME + "/.cache"), "chameleon", "deck.json")
CURATED = os.path.join(SHELL, "services", "deck", "curated")
EXTRA_BIN = [HOME + "/.local/bin", HOME + "/.cargo/bin"]
RC_FILES = [HOME + "/.zshrc", HOME + "/.config/fish/config.fish", HOME + "/.config/fish/functions"]
BIN_GROUP = "FISH & BIN"


def run(cmd, timeout=4):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def path_dirs():
    seen, out = set(), []
    for d in os.environ.get("PATH", "").split(":") + EXTRA_BIN:
        if d and d not in seen and os.path.isdir(d):
            seen.add(d)
            out.append(d)
    return out


def signature():
    paths = path_dirs() + RC_FILES + [CURATED, os.path.join(SHELL, "tools"), os.path.join(SHELL, "presets"), __file__]
    parts = []
    for p in paths:
        try:
            parts.append("%s:%d" % (p, os.stat(p).st_mtime_ns))
        except OSError:
            parts.append(p + ":-")
    try:
        parts += ["%s:%d" % (f, os.stat(os.path.join(CURATED, f)).st_mtime_ns) for f in sorted(os.listdir(CURATED))]
    except OSError:
        pass
    return "|".join(parts)


def executables(dirs):
    found = {}
    for d in dirs:
        try:
            for name in os.listdir(d):
                p = os.path.join(d, name)
                if name not in found and os.access(p, os.X_OK) and os.path.isfile(p):
                    found[name] = p
        except OSError:
            continue
    return found


def item(id_, kind, tab, group, name, blurb="", run_="", tui=False, installed=True, source="scan", **extra):
    d = {"id": id_, "kind": kind, "tab": tab, "group": group, "name": name, "blurb": blurb,
         "run": run_ or name, "tui": tui, "installed": installed, "source": source,
         "placeholders": re.findall(r"<([a-z0-9_-]+)>", run_ or name)}
    d.update(extra)
    return d


def curated(bins):
    out = []
    try:
        files = sorted(f for f in os.listdir(CURATED) if f.endswith(".json"))
    except OSError:
        return out
    for f in files:
        try:
            with open(os.path.join(CURATED, f)) as fh:
                data = json.load(fh)
        except (OSError, ValueError):
            continue
        set_id = f[:-5]
        for it in data.get("items", []):
            cmd = it.get("run", it.get("name", ""))
            binary = it.get("bin") or cmd.split()[0] if cmd else ""
            tui = bool(it.get("tui"))
            out.append(item("%s.%s" % (set_id, it.get("slug") or re.sub(r"[^a-z0-9]+", "-", it["name"].lower()).strip("-")),
                            "tui" if tui else it.get("kind", "cmd"), it.get("tab") or ("TOOLS" if tui else "COMMANDS"),
                            data.get("group", set_id.upper()), it["name"], it.get("blurb", ""), cmd, tui,
                            binary in bins or binary.startswith(("chameleon", "~", "/")), "curated",
                            anatomy=it.get("anatomy", []), bin=binary))
    return out


def scripts(bins, taken):
    out = []
    for d in EXTRA_BIN:
        try:
            names = sorted(os.listdir(d))
        except OSError:
            continue
        for n in names:
            if n in bins and n not in taken and not n.startswith("."):
                out.append(item("bin." + n, "script", "TOOLS", BIN_GROUP, n, "Executable in " + d.replace(HOME, "~"), n, bin=n))
                taken.add(n)
    tools = os.path.join(SHELL, "tools")
    for n in sorted(os.listdir(tools)):
        p = os.path.join(tools, n)
        if n.endswith((".sh", ".py", ".mjs")) and os.access(p, os.X_OK):
            out.append(item("tools." + n, "script", "TOOLS", "CHAMELEON // IPC", "tools/" + n,
                            first_comment(p), p.replace(HOME, "~"), bin=n))
    return out


def first_comment(path):
    try:
        with open(path) as fh:
            for line in list(fh)[:6]:
                m = re.match(r'\s*(?:#|//|""")\s*(?:Chameleon\s*[·—-]\s*)?(?:tools/\S+\s*)?(.+)', line)
                if m and not line.startswith("#!") and len(m.group(1)) > 8:
                    return m.group(1).strip()[:90]
    except OSError:
        pass
    return ""


def shell_words():
    out = []
    fdir = HOME + "/.config/fish/functions"
    names = [f[:-5] for f in sorted(os.listdir(fdir))] if os.path.isdir(fdir) else []
    try:
        with open(HOME + "/.config/fish/config.fish") as fh:
            names += re.findall(r"^\s*function\s+([\w-]+)", fh.read(), re.M)
    except OSError:
        pass
    for n in dict.fromkeys(names):
        if re.match(r"^[a-z][a-z0-9_-]{1,30}$", n) and not n.startswith(("fish_", "_")):
            out.append(item("fn." + n, "fn", "COMMANDS", BIN_GROUP, n, "fish function", n))
    for line in run(["fish", "-c", "abbr --show"]).splitlines():
        m = re.match(r"abbr -a (?:--\S+ )*(?:-- )?(\S+) (.+)$", line)
        if m:
            exp = m.group(2).strip("'\"")
            out.append(item("abbr." + m.group(1), "alias", "COMMANDS", BIN_GROUP, m.group(1), "expands to: " + exp, exp))
    try:
        with open(HOME + "/.zshrc") as fh:
            for line in fh:
                m = re.match(r"\s*alias\s+([\w.-]+)=['\"]?(.+?)['\"]?\s*$", line)
                if m:
                    out.append(item("alias." + m.group(1), "alias", "COMMANDS", BIN_GROUP, m.group(1), "zsh alias: " + m.group(2), m.group(2)))
    except OSError:
        pass
    return out


def ipc():
    out, target = [], ""
    for line in run(["qs", "ipc", "-p", SHELL, "show"], 5).splitlines():
        if line.startswith("target "):
            target = line.split()[1]
            continue
        m = re.match(r"\s+function (\w+)\((.*?)\)", line)
        if target == "chameleon" and m:
            args = " ".join("<%s>" % a.split(":")[0].strip() for a in m.group(2).split(",") if a.strip())
            cmd = ("qs ipc -p %s call chameleon %s %s" % (SHELL.replace(HOME, "~"), m.group(1), args)).strip()
            out.append(item("ipc." + m.group(1), "ipc", "COMMANDS", "CHAMELEON // IPC", ("chameleon %s %s" % (m.group(1), args)).strip(),
                            "Shell IPC call", cmd))
    for f in sorted(os.listdir(os.path.join(SHELL, "presets"))):
        if f.endswith(".json"):
            n = f[:-5]
            out.append(item("preset." + n, "ipc", "COMMANDS", "CHAMELEON // IPC", "chameleon preset " + n, "Apply this bar preset live",
                            "qs ipc -p %s call chameleon preset %s" % (SHELL.replace(HOME, "~"), n)))
    return out


MODS = [(64, "SUPER"), (4, "CTRL"), (8, "ALT"), (1, "SHIFT")]
# plain Linux labels only (no symbol glyphs): SUPER+SHIFT+T, ENTER, LEFT, WHEELDOWN
KEYMAP = {"RETURN": "ENTER", "mouse:272": "LMB", "mouse:273": "RMB", "mouse_down": "WHEELDOWN", "mouse_up": "WHEELUP",
          "left": "LEFT", "right": "RIGHT", "up": "UP", "down": "DOWN", "space": "SPACE", "Print": "PRINT", "grave": "`",
          # media keys as short cap labels (no "+": combos are split on it)
          "XF86AudioRaiseVolume": "VOL UP", "XF86AudioLowerVolume": "VOL DOWN", "XF86AudioMute": "MUTE",
          "XF86AudioMicMute": "MIC MUTE", "XF86MonBrightnessUp": "BRIGHT UP", "XF86MonBrightnessDown": "BRIGHT DOWN",
          "XF86AudioPlay": "PLAY", "XF86AudioPause": "PAUSE", "XF86AudioNext": "NEXT", "XF86AudioPrev": "PREV",
          "XF86AudioStop": "STOP"}


# Enter on these rows refuses: they can't be taken back (log out, panic) or are rescue binds for a frozen session
RISKY = re.compile(r"no confirmation|panic|not responding|rescue", re.I)


def keys():
    try:
        binds = json.loads(run(["hyprctl", "binds", "-j"]) or "[]")
    except ValueError:
        return []
    rows, order = {}, []
    for b in binds:
        d = (b.get("description") or "").strip()
        if not d:
            continue
        k = b.get("key", "")
        name = KEYMAP.get(k) or (re.sub(r"([a-z])([A-Z])", r"\1 \2", k[4:]).upper() if k.startswith("XF86") else k.upper())
        combo = "+".join([m for bit, m in MODS if b.get("modmask", 0) & bit] + [name])
        if d not in rows:
            rows[d] = []
            order.append(d)
        if combo not in rows[d]:
            rows[d].append(combo)
    out = []
    for d in order:
        cat, _, text = d.partition(":")
        cat, text = (cat.strip(), text.strip()) if text else ("Other", d)
        out.append(item("key." + re.sub(r"[^a-z0-9]+", "-", d.lower()).strip("-"), "key", "KEYS", "KEYS // " + cat.upper(),
                        text, rows[d][0], "", keys=rows[d], source="hyprctl", desc=d,
                        runnable=not RISKY.search(d)))
    return out


def setups():
    """Workspace setups from ~/.config/hypr/setups.json (the Setups panel, Super+U): one deck row each, launched with
    hypr/scripts/setup.py <id>. Read every scan (not cached): the file is small and edited by hand."""
    path = os.path.join(HOME, ".config", "hypr", "setups.json")
    script = os.path.join(HOME, ".config", "hypr", "scripts", "setup.py")
    if not os.access(script, os.X_OK):
        return []
    try:
        with open(path) as fh:
            data = json.load(fh)
    except (OSError, ValueError):
        return []
    out = []
    for s in data.get("setups", []) if isinstance(data, dict) else []:
        sid = str(s.get("id", "")) if isinstance(s, dict) else ""
        if not re.fullmatch(r"[a-z0-9_-]{1,32}", sid):
            continue
        out.append(item("setup." + sid, "cmd", "COMMANDS", "SETUPS // WORKSPACES", "Setup: " + str(s.get("name") or sid),
                        str(s.get("desc", "")), "~/.config/hypr/scripts/setup.py " + sid, source="setups"))
    return out


def slow():
    sig = signature()
    try:
        with open(CACHE) as fh:
            c = json.load(fh)
        if c.get("sig") == sig:
            return c["items"]
    except (OSError, ValueError, KeyError):
        pass
    bins = executables(path_dirs())
    cur = curated(bins)
    taken = {i.get("bin", "") for i in cur}
    items = cur + scripts(bins, taken) + shell_words() + ipc()
    os.makedirs(os.path.dirname(CACHE), exist_ok=True)
    tmp = CACHE + ".tmp"
    with open(tmp, "w") as fh:
        json.dump({"sig": sig, "items": items}, fh)
    os.replace(tmp, CACHE)
    return items


if __name__ == "__main__":
    os.makedirs(os.path.join(os.environ.get("XDG_STATE_HOME", HOME + "/.local/state"), "chameleon"), exist_ok=True)
    json.dump(keys() + setups() + slow(), sys.stdout, separators=(",", ":"))
