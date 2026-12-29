#!/usr/bin/env python3
"""Chameleon · tools/deck-scan.py SHELL_DIR — Command Deck discovery.

Prints one JSON array of deck items on stdout. Sources: Hyprland binds (always fresh), curated sets
(services/deck/curated/*.json, the explanation layer), executables on $PATH, ~/.local/bin and ~/.cargo/bin,
Chameleon tools/, fish functions + abbreviations, zsh aliases, Chameleon IPC and presets.
The slow half (everything but keys) is cached in ~/.cache/chameleon/deck.json and rebuilt only when a
PATH directory, an rc file, one of your scripts or a curated set changes. Every subprocess is an argument list with a timeout.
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
SCRIPTS, PROGRAMS, WORDS = "Your scripts", "Other programs in your home folder", "Your functions & aliases"
SHELL_RUN = SHELL.replace(HOME, "~")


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
    # a script edited in place leaves its folder's time alone, and its first comment is its description
    for d in EXTRA_BIN[:1] + RC_FILES[2:]:
        try:
            parts += ["%s:%d" % (e.name, e.stat().st_mtime_ns) for e in sorted(os.scandir(d), key=lambda e: e.name) if e.is_file()]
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


def curated_sets():
    """[(set id, its JSON)] in the order the deck shows them ("order" in each file)."""
    out = []
    try:
        files = sorted(f for f in os.listdir(CURATED) if f.endswith(".json"))
    except OSError:
        return out
    for f in files:
        try:
            with open(os.path.join(CURATED, f)) as fh:
                out.append((f[:-5], json.load(fh)))
        except (OSError, ValueError):
            continue
    return sorted(out, key=lambda s: s[1].get("order", 99))


def curated(bins):
    out = []
    for set_id, data in curated_sets():
        for it in data.get("items", []):
            cmd = it.get("run", it.get("name", "")).replace("~/.config/quickshell/chameleon", SHELL_RUN)
            binary = it.get("bin") or cmd.split()[0].split("/")[-1] if cmd else ""
            # what must be installed for the row to run: "needs" when the row starts one of Chameleon's own scripts
            needs = it.get("needs") or it.get("bin") or cmd.split()[0] if cmd else ""
            tui = bool(it.get("tui"))
            out.append(item("%s.%s" % (set_id, it.get("slug") or re.sub(r"[^a-z0-9]+", "-", it["name"].lower()).strip("-")),
                            "tui" if tui else it.get("kind", "cmd"), it.get("tab") or ("TOOLS" if tui else "COMMANDS"),
                            data.get("group", set_id.upper()), it["name"], it.get("blurb", ""), cmd, tui,
                            needs in bins or needs.startswith(("~", "/")), "curated",
                            anatomy=it.get("anatomy", []), bin=binary, words=data.get("words", "")))
    return out


def scripts(bins, taken):
    """Your own scripts, then everything else that installers put in ~/.local/bin and ~/.cargo/bin."""
    own, other = [], []
    for d in EXTRA_BIN:
        try:
            names = sorted(os.listdir(d))
        except OSError:
            continue
        for n in names:
            if n not in bins or n in taken or n.startswith("."):
                continue
            taken.add(n)
            path = os.path.join(d, n)
            mine = own_script(path)
            blurb = (first_comment(path, n) if mine else "") or "%s in %s" % ("Script" if mine else "Program", d.replace(HOME, "~"))
            (own if mine else other).append(item("bin." + n, "script", "TOOLS", SCRIPTS if mine else PROGRAMS, n, blurb, n, bin=n))
    return own + other


def own_script(path):
    """True for a script you wrote; false for binaries and for launchers a package manager put there."""
    real = os.path.realpath(path)
    if re.search(r"/(\.cargo|\.npm|\.bun|node_modules|site-packages|\.local/(share|lib)|\.local/opt)/", real):
        return False
    try:
        with open(real, "rb") as fh:
            head = fh.read(600)
    except OSError:
        return False
    # pip, pipx and uv write a small Python launcher: "from pkg import main … sys.exit(main())"
    return head.startswith(b"#!") and not (b"sys.exit(" in head and re.search(rb"^from \S+ import \S+", head, re.M) and len(head) < 600)


def shell_tools():
    """Chameleon's own tools/: the shell starts these itself, so they are "aside" — listed only when a search finds them."""
    out = []
    tools = os.path.join(SHELL, "tools")
    for n in sorted(os.listdir(tools)):
        p = os.path.join(tools, n)
        if n.endswith((".sh", ".py", ".mjs")) and os.access(p, os.X_OK):
            out.append(item("tools." + n, "script", "TOOLS", "Chameleon's own scripts", "tools/" + n,
                            first_comment(p, n), p.replace(HOME, "~"), bin=n, aside=True))
    return out


def first_comment(path, name):
    """What a script's first comment line says it does, without its own name in front."""
    try:
        with open(path, errors="replace") as fh:
            for line in [next(fh, "") for _ in range(8)]:
                m = re.match(r'\s*(?:#|//|""")\s*(?:Chameleon[^·]*·\s*)?(.+)', line)
                if line.startswith("#!") or not m or re.match(r"(shellcheck|-\*-|vim:)", m.group(1)):
                    continue
                text = re.sub(r"^(?:tools/)?%s\b" % re.escape(name), "", m.group(1).strip().removesuffix('"""'))
                text = re.sub(r"^\s*[-—–:·]+\s*", "", text).strip()
                if len(text) > 8:
                    return text[0].upper() + text[1:120]
    except OSError:
        pass
    return ""


def shell_words():
    out = []
    fdir = HOME + "/.config/fish/functions"
    names = [f[:-5] for f in sorted(os.listdir(fdir)) if f.endswith(".fish")] if os.path.isdir(fdir) else []
    says = {}   # function name to its --description
    for path in ["%s/%s.fish" % (fdir, n) for n in names] + [HOME + "/.config/fish/config.fish"]:
        try:
            with open(path, errors="replace") as fh:
                for n, rest in re.findall(r"^\s*function\s+([\w-]+)(.*)", fh.read(), re.M):
                    if path.endswith("config.fish"):
                        names.append(n)
                    m = re.search(r"(?:--description|-d)[ =](['\"])(.+?)\1", rest)
                    if m:
                        says[n] = m.group(2)
        except OSError:
            pass
    for n in dict.fromkeys(names):
        if re.match(r"^[a-z][a-z0-9_-]{1,30}$", n) and not n.startswith(("fish_", "_")):
            out.append(item("fn." + n, "fn", "COMMANDS", WORDS, n, says.get(n) or "Fish function", n))
    for line in run(["fish", "-c", "abbr --show"]).splitlines():
        m = re.match(r"abbr -a (?:--\S+ )*(?:-- )?(\S+) (.+)$", line)
        if m:
            exp = m.group(2).strip("'\"")
            out.append(item("abbr." + m.group(1), "alias", "COMMANDS", WORDS, m.group(1), "Short for: " + exp, exp))
    try:
        with open(HOME + "/.zshrc") as fh:
            for line in fh:
                m = re.match(r"\s*alias\s+([\w.-]+)=['\"]?(.+?)['\"]?\s*$", line)
                if m:
                    out.append(item("alias." + m.group(1), "alias", "COMMANDS", WORDS, m.group(1), "Short for: " + m.group(2), m.group(2)))
    except OSError:
        pass
    return out


def ipc():
    """Chameleon's IPC calls. The ones chameleon.json names in plain words are listed; the rest only answer a search."""
    out, target, calls = [], "", {}
    named = dict(curated_sets()).get("chameleon", {}).get("ipc", {})
    for line in run(["qs", "ipc", "-p", SHELL, "show"], 5).splitlines():
        if line.startswith("target "):
            target = line.split()[1]
            continue
        m = re.match(r"\s+function (\w+)\((.*?)\)", line)
        if target == "chameleon" and m:
            calls[m.group(1)] = " ".join("<%s>" % a.split(":")[0].strip() for a in m.group(2).split(",") if a.strip())
    for fn in sorted(calls, key=lambda f: (list(named).index(f) if f in named else len(named), f)):
        # [name, what it does] and "cmd" when the call prints an answer to read in the terminal
        name, blurb, kind = (named.get(fn, ["chameleon %s %s" % (fn, calls[fn]), "For scripts and keybinds"]) + ["ipc"])[:3]
        cmd = ("qs ipc -p %s call chameleon %s %s" % (SHELL_RUN, fn, calls[fn])).strip()
        out.append(item("ipc." + fn, kind, "COMMANDS", "Open in Chameleon" if fn in named else "Chameleon calls",
                        name.strip(), blurb, cmd, words="chameleon ipc", aside=fn not in named))
    for f in sorted(os.listdir(os.path.join(SHELL, "presets"))):
        if f.endswith(".json"):
            n = f[:-5]
            try:
                with open(os.path.join(SHELL, "presets", f)) as fh:
                    title = str(json.load(fh).get("name") or n)
            except (OSError, ValueError, AttributeError):
                title = n
            out.append(item("preset." + n, "ipc", "COMMANDS", "Looks", title, "Try this look. It goes back by itself unless you keep it.",
                            "qs ipc -p %s call chameleon preset %s" % (SHELL_RUN, n), words="chameleon preset " + n))
    return out


MODS = [(64, "SUPER"), (4, "CTRL"), (8, "ALT"), (1, "SHIFT")]
# plain Linux labels only (no symbol glyphs): SUPER+SHIFT+T, ENTER, LEFT, WHEELDOWN
KEYMAP = {"RETURN": "ENTER", "mouse:272": "LMB", "mouse:273": "RMB", "mouse_down": "WHEELDOWN", "mouse_up": "WHEELUP",
          "left": "LEFT", "right": "RIGHT", "up": "UP", "down": "DOWN", "space": "SPACE", "Print": "PRINT", "grave": "`",
          "slash": "/", "comma": ",", "period": ".", "minus": "-", "equal": "=", "semicolon": ";", "apostrophe": "'", "bracketleft": "[", "bracketright": "]", "backslash": "\\",
          # media keys as short cap labels (no "+": combos are split on it)
          "XF86AudioRaiseVolume": "VOL UP", "XF86AudioLowerVolume": "VOL DOWN", "XF86AudioMute": "MUTE",
          "XF86AudioMicMute": "MIC MUTE", "XF86MonBrightnessUp": "BRIGHT UP", "XF86MonBrightnessDown": "BRIGHT DOWN",
          "XF86AudioPlay": "PLAY", "XF86AudioPause": "PAUSE", "XF86AudioNext": "NEXT", "XF86AudioPrev": "PREV",
          "XF86AudioStop": "STOP"}


# keys saved by their place on the board (Shift with a sign): named as on a US keyboard
CODES = dict(zip(range(10, 22), "1234567890-=")) | {34: "[", 35: "]", 47: ";", 48: "'", 49: "`", 51: "\\", 59: ",", 60: ".", 61: "/", 94: "<"}
KEYNAMES = {k.lower(): v for k, v in KEYMAP.items()}      # configs write Return, return or RETURN

# Enter on these rows refuses: they can't be taken back (log out, panic) or are rescue binds for a frozen session
RISKY = re.compile(r"no confirmation|panic|not responding|rescue", re.I)


def label(mask, key):
    """64, "slash" → "SUPER+/"."""
    name = KEYNAMES.get(key.lower())
    if not name and key.startswith("code:"):
        name = CODES.get(int(key[5:]), "KEY " + key[5:])
    if not name and key[:4].lower() == "xf86":
        name = re.sub(r"([a-z])([A-Z])", r"\1 \2", key[4:]).upper()
    return "+".join([m for bit, m in MODS if mask & bit] + [name or key.upper()])


def given():
    """The deck rows that were given keys (tools/deck-keys.py): {(description, combo): the row}."""
    try:
        with open(os.path.join(os.environ.get("XDG_STATE_HOME") or HOME + "/.local/state", "chameleon", "deck-keys.json")) as fh:
            return {("Deck: " + " ".join(o["name"].split()), o["to"]): {"own": o["id"], "argv": o["run"]} for o in json.load(fh).get("own", [])}
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return {}


def moved():
    """The shortcuts changed in the deck (tools/deck-keys.py): {(description, combo now): combo in your settings}."""
    try:
        with open(os.path.join(os.environ.get("XDG_STATE_HOME") or HOME + "/.local/state", "chameleon", "deck-keys.json")) as fh:
            return {(m["desc"], m["to"]): m["from"] for m in json.load(fh)["moves"]}
    except (OSError, ValueError, KeyError, TypeError):
        return {}


def keys():
    try:
        binds = json.loads(run(["hyprctl", "binds", "-j"]) or "[]")
    except ValueError:
        return []
    rows, order, combos, origin, was, own = {}, [], {}, {}, moved(), given()
    unnamed, mine = set(), {}
    for b in binds:
        d = (b.get("description") or "").strip()
        k = b.get("key", "") or ("code:%s" % b["keycode"] if b.get("keycode") else "")
        if not k:
            continue
        raw = "%d:%s" % (b.get("modmask", 0), k.lower())
        combo, home = label(b.get("modmask", 0), k), was.get((d, raw))
        home = home and label(int(home.partition(":")[0]), home.partition(":")[2])
        if not d:
            # a bind nobody described: say what it does as Hyprland stores it. One from Lua holds only a number: say its keys
            lua = b.get("dispatcher") == "__lua" or not b.get("dispatcher")
            what = "" if lua else " ".join(("%s %s" % (b["dispatcher"], b.get("arg") or "")).split())
            d = "No description: " + (what or home or combo)
            unnamed.add(d)
        if d not in rows:
            rows[d], combos[d] = [], []
            order.append(d)
        if combo not in rows[d]:
            rows[d].append(combo)
            combos[d].append(raw)
        if home:
            origin[d] = home
        if (d, raw) in own:
            mine[d] = own[(d, raw)]
    out, taken = [], set()
    for d in sorted(order, key=lambda d: d in unnamed):      # the ones without a description last
        cat, _, text = d.partition(":")
        cat, text = ("Your own" if d in mine else cat.strip(), text.strip()) if text else ("Other", d)
        ident = "key." + re.sub(r"[^a-z0-9]+", "-", d.lower()).strip("-")
        while ident in taken:      # "workspace +1" and "workspace -1"
            ident += "-2"
        taken.add(ident)
        out.append(item(ident, "key", "KEYS", "KEYS // " + cat.upper(),
                        text, rows[d][0], "", keys=rows[d], source="hyprctl", desc="" if d in unnamed else d,
                        runnable=d not in unnamed and not RISKY.search(d), combos=combos[d], was=origin.get(d, ""), **mine.get(d, {})))
    return out


def front_window():
    """The window you were in when the deck opened."""
    for args in (["activewindow"], ["clients"]):
        try:
            got = json.loads(run(["hyprctl", *args, "-j"]) or "null")
        except ValueError:
            continue
        rows = got if isinstance(got, list) else [got]
        for w in rows:
            if isinstance(w, dict) and w.get("class") and (args[0] == "activewindow" or w.get("focusHistoryID") == 0):
                return w
    return {}


def inside(pid, title, names):
    """The name in `names` of the program that has the keyboard in terminal window `pid`; "" when that is not clear."""
    kids, front = {}, []
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        try:
            with open("/proc/%s/stat" % d) as fh:
                text = fh.read()
        except OSError:
            continue
        f = text[text.rindex(")") + 2:].split()       # state ppid pgrp session tty tpgid
        kids.setdefault(int(f[1]), []).append((int(d), text[text.index("(") + 1:text.rindex(")")], int(f[2]), int(f[5])))
    todo = [pid]
    while todo:
        for child, name, group, wants in kids.get(todo.pop(), []):
            todo.append(child)
            if wants > 0 and group == wants and child == group:
                front.append(name.lower())
    # several tabs or splits: only the one the title names
    if len(front) > 1:
        front = [n for n in front if re.search(r"(^|\W)%s(\W|$)" % re.escape(n), title.lower())]
    known = [n for n in front if n in names]
    return known[0] if len(set(known)) == 1 and len(set(front)) == 1 else ""


def kitty_maps(keys):
    """What kitty.conf says instead of kitty's own shortcuts. keys: [[keys, what it does, kitty's name for it]]."""
    try:
        with open(HOME + "/.config/kitty/kitty.conf") as fh:
            lines = [ln.split(None, 2) for ln in fh if re.match(r"\s*(map|kitty_mod|clear_all_shortcuts)\s", ln)]
    except OSError:
        return keys
    names = {"kitty_mod": "ctrl+shift", "control": "ctrl", "cmd": "super", "equal": "=", "minus": "-", "escape": "ESCAPE", "return": "enter"}
    for ln in lines:
        if ln[0] == "kitty_mod" and len(ln) > 1:
            names["kitty_mod"] = ln[1]

    def plain(combo):
        combo = combo[:-1] + "plus" if combo.endswith("++") else combo      # PLUS by name: "+" is what the keys are joined with
        parts = "+".join(names.get(p, p) for p in combo.lower().split("+")).upper().split("+")
        return "+".join([m for _, m in MODS if m in parts] + [p for p in parts if p and p not in [m for _, m in MODS]])
    own = {plain("kitty_mod+" + k.partition("CTRL+SHIFT+")[2]) if k.startswith("CTRL+SHIFT+") else k: (does, act) for k, does, act in keys}
    if any(ln[0] == "clear_all_shortcuts" and ln[1:2] == ["yes"] for ln in lines):
        own = {}
    says = {act: does for _, does, act in keys}
    for ln in lines:
        if ln[0] == "map" and len(ln) > 1 and not ln[1].startswith("--"):
            act = ln[2].strip() if len(ln) > 2 else "no_op"
            own.pop(plain(ln[1]), None)
            if act not in ("no_op", "discard_event") and ">" not in ln[1]:
                own[plain(ln[1])] = (says.get(act, act.replace("_", " ")), act)
    return [[k, does, act] for k, (does, act) in own.items()]


def app_keys():
    """The shortcuts of the program in front (services/deck/AppKeys.json), the one inside a terminal before the terminal's."""
    win = front_window()
    try:
        with open(os.path.join(SHELL, "services", "deck", "AppKeys.json")) as fh:
            apps = json.load(fh)["apps"]
    except (OSError, ValueError, KeyError):
        return []
    cls = str(win.get("class", "")).lower()
    found = [a for a in apps if not a.get("tui") and cls in a["match"]]
    if win.get("pid") and (found and found[0]["name"] in ("kitty", "Ghostty", "foot", "Alacritty") or "term" in cls):
        name = inside(int(win["pid"]), str(win.get("title", "")), {m for a in apps if a.get("tui") for m in a["match"]})
        found = [a for a in apps if a.get("tui") and name in a["match"]] + found
    out = []
    for a in found:
        for combo, does, *_ in kitty_maps(a["keys"]) if a["name"] == "kitty" else a["keys"]:
            slug = re.sub(r"[^a-z0-9]+", "-", (a["name"] + "." + does).lower()).strip("-")
            out.append(item("app." + slug, "key", "KEYS", "IN " + a["name"].upper(), does, "", combo, source="app", front=True, keys=[combo],
                            app=a["name"], window=str(win.get("address", "")), desc="", runnable=" then " not in combo and bool(win.get("address"))))
    return list({i["id"]: i for i in out}.values())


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
        out.append(item("setup." + sid, "cmd", "COMMANDS", "Workspace setups", str(s.get("name") or sid),
                        str(s.get("desc", "")), "~/.config/hypr/scripts/setup.py " + sid, source="setups", words="setup"))
    return out


def skins():
    """Your skins (tools/skins.py): the view with all of them, the way back, and one row to put each on straight away."""
    call = "qs ipc -p %s call skins " % SHELL_RUN
    out = [item("skins.toggle", "ipc", "COMMANDS", "Skins", "Skins", "Save how your desktop looks and switch between them.", call + "toggle", words="look theme")]
    folder = os.path.join(os.environ.get("CHAMELEON_STATE_DIR") or HOME + "/.local/state/chameleon", "skins")
    try:
        files = sorted(os.listdir(folder))
    except OSError:
        return out
    if "before.json" in files:
        out.append(item("skins.back", "ipc", "COMMANDS", "Skins", "Go back to the look before", "What you had before the last skin.", call + "back", words="skin undo"))
    for f in files:
        sid = f[:-5]
        if not f.endswith(".json") or not re.fullmatch(r"s[a-z0-9]{1,31}", sid):
            continue
        try:
            with open(os.path.join(folder, f)) as fh:
                name = str(json.load(fh).get("name") or sid)
        except (OSError, ValueError, AttributeError):
            continue
        out.append(item("skin." + sid, "ipc", "COMMANDS", "Skins", name, "Put this skin on. You can go back.", call + "wear " + sid, source="skins", words="skin look"))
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
    keep = [i for i in cur if not i["id"].startswith("chameleon.")]      # Chameleon's upkeep commands come after your own things
    items = keep + scripts(bins, taken) + shell_words() + ipc() + [i for i in cur if i not in keep] + shell_tools()
    os.makedirs(os.path.dirname(CACHE), exist_ok=True)
    tmp = CACHE + ".tmp"
    with open(tmp, "w") as fh:
        json.dump({"sig": sig, "items": items}, fh)
    os.replace(tmp, CACHE)
    return items


if __name__ == "__main__":
    os.makedirs(os.path.join(os.environ.get("XDG_STATE_HOME", HOME + "/.local/state"), "chameleon"), exist_ok=True)
    json.dump(app_keys() + keys() + setups() + skins() + slow(), sys.stdout, separators=(",", ":"))
