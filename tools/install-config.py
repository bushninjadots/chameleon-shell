#!/usr/bin/env python3
"""install-config.py — the edits install.sh makes to other programs' configuration, each undone by "remove".

  install-config.py hypr status|add|remove      Hyprland: one line in hyprland.lua that loads chameleon.lua next to it
  install-config.py matugen status|add|remove   Matugen: the templates that colour the shell from the wallpaper

status prints new (not connected), ours (connected by this script) or own (the user wired the shell in themselves).
A file that gets a line is copied to <name>.before-chameleon first, once. chameleon.lua is written once and then the user's.
Exit: 0 ok, 1 could not (stdout says why), 2 usage.
"""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import tomllib

HOME = Path.home()
HYPR = HOME / ".config/hypr"
SHELL = "~/.config/quickshell/chameleon"
IPC = f"qs ipc -p {SHELL} call "
MARK = "added by Chameleon's install.sh"
HOOK = f'pcall(dofile, os.getenv("HOME") .. "/.config/hypr/chameleon.lua")  -- {MARK}'
MAIN = HYPR / "hyprland.lua"      # Hyprland 0.57 and later read nothing else
EXAMPLE = Path("/usr/share/hypr/hyprland.lua")
# keys, description (the Command Deck shows it; the word before the colon is its group), command
KEYS = [      # "a | b" gives b to who already uses a
    ("SUPER + SPACE", "Shell: Launcher", IPC + "chameleon launcher"),
    ("SUPER + N", "Shell: Control centre", IPC + "chameleon bento home"),
    ("SUPER + TAB", "Shell: Workspaces", IPC + "chameleon workspaces"),
    ("SUPER + W", "Shell: Wallpapers", IPC + "chameleon wallpaper"),
    ("SUPER + SHIFT + S", "Shell: Skins", IPC + "skins toggle"),
    ("SUPER + COMMA", "Shell: Settings", IPC + "cfg toggle"),
    ("SUPER + SHIFT + E", "Shell: Edit the bar", IPC + "chameleon edit"),
    ("SUPER + H", "Shell: All keys", IPC + "chameleon keys"),
    ("SUPER + O", "Shell: Privacy", IPC + "chameleon privacy"),
    ("SUPER + U", "Shell: Workspace setups", IPC + "chameleon setups"),
    ("SUPER + ESCAPE", "Shell: Power menu", IPC + "chameleon power"),
    ("SUPER + L", "Shell: Lock", f"{SHELL}/tools/lock.sh --pour"),
    ("SUPER + GRAVE", "Tools: Dropdown terminal", f"{SHELL}/integrations/dropdown/dropdown.sh"),
    ("SUPER + T", "Tools: Notes", IPC + "chameleon notes"),
    ("SUPER + SHIFT + T", "Tools: Quick note", IPC + "chameleon noteCapture"),
    ("SUPER + SHIFT + V", "Tools: Clipboard", IPC + "chameleon clipboard"),
    ("ALT + M", "Tools: Music player", IPC + "chameleon inkwell"),
    ("SUPER + M | SUPER + SHIFT + M", "Tools: Full-screen music player", IPC + "chameleon music"),
    ("SUPER + CTRL + M", "Tools: Visualiser screen", IPC + "chameleon visuals"),
    ("SUPER + S | SUPER + SHIFT + D", "Tools: Stash", IPC + "chameleon stash"),
    ("SUPER + Y", "Tools: Activity history", IPC + "timeline toggle"),
    ("SUPER + SHIFT + G", "Tools: Search by picture", IPC + "chameleon lens"),
    ("SUPER + SHIFT + C", "Tools: Colour picker", IPC + "essentials colorpick"),
    ("PRINT", "Tools: Screenshot of a region", IPC + "chameleon capture region"),
    ("SHIFT + PRINT", "Tools: Screenshot of the screen", IPC + "chameleon capture screen"),
    ("SUPER + SHIFT + R", "Tools: Record a region, again to stop", IPC + "chameleon record region"),
]
START = [
    "dbus-update-activation-environment --systemd PATH WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE; systemctl --user restart chameleon.service",
    "pgrep -u \"$(id -u)\" -x awww-daemon >/dev/null || awww-daemon",
    f"{SHELL}/tools/starter.py first",      # after a new install: the first wallpaper, and the keys to know; does nothing later
    "command -v cliphist >/dev/null && ! pgrep -u \"$(id -u)\" -f 'wl-paste.*cliphist' >/dev/null && wl-paste --watch cliphist store",
]
MODS = {"SUPER", "SHIFT", "ALT", "CTRL"}
ALIAS = {"MOD4": "SUPER", "WIN": "SUPER", "LOGO": "SUPER", "META": "SUPER", "CONTROL": "CTRL", "MOD1": "ALT"}


def write(path, text):
    """Replace a file in one step. A symlink (dotfiles kept elsewhere) stays one."""
    path = path.resolve()
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=path.parent)
    with os.fdopen(fd, "w") as f:
        f.write(text)
    os.chmod(tmp, path.stat().st_mode & 0o777 if path.exists() else 0o644)
    os.replace(tmp, path)


def append(path, text):
    old = path.read_text()
    copy = path.with_name(path.name + ".before-chameleon")
    if not copy.exists():
        shutil.copy2(path, copy)
    write(path, old + ("" if old.endswith("\n") or not old else "\n") + text)


# ── Hyprland ──────────────────────────────────────────────────────────────────────────────────────────────────────
def config_files():
    """The user's own configuration, without what the shell and this script write."""
    skip = ("chameleon.lua", "chameleon-runtime.lua", "chameleon-colors.lua")
    return [p for p in sorted(HYPR.rglob("*.lua")) if p.is_file() and p.name not in skip]


def code(path):
    return [line for line in path.read_text(errors="replace").splitlines() if not line.lstrip().startswith("--")]


def status():
    lines = [line for path in config_files() for line in code(path)]
    if any(MARK in line for line in lines):
        return "ours"
    return "own" if any(re.search(r"quickshell/chameleon|chameleon-runtime|chameleon\.service", line) for line in lines) else "new"


def combo(text):
    parts = [ALIAS.get(p, p) for p in re.split(r"[\s+_&]+", text.upper()) if p]
    return frozenset(parts)


def taken():
    """Key combinations in use: read from the configuration, and from Hyprland itself when it runs."""
    used = set()
    for path in config_files():
        text = "\n".join(code(path))
        names = dict(re.findall(r'^\s*(?:local\s+)?(\w+)\s*=\s*"([^"]*)"', text, re.M))
        for expr in re.findall(r"\bbind\(\s*([^,\n]+),", text):
            pieces = [p.strip() for p in expr.split("..")]
            used.add(combo(" ".join(p.strip("\"'") if p[:1] in "\"'" else names.get(p, "?") for p in pieces)))
    try:
        rows = json.loads(subprocess.run(["hyprctl", "binds", "-j"], capture_output=True, text=True, timeout=4, check=True).stdout)
        bits = ((64, "SUPER"), (4, "CTRL"), (8, "ALT"), (1, "SHIFT"))
        used |= {combo(" ".join([name for bit, name in bits if row.get("modmask", 0) & bit] + [str(row.get("key", ""))])) for row in rows}
    except (OSError, ValueError, subprocess.SubprocessError, AttributeError):
        pass
    return used


def free(used):
    """The shell's keys that are free, and the ones the user has already given away: ([(key, description, command)], [text])"""
    ours, busy = [], []
    for keys, name, command in KEYS:
        options = [k.strip() for k in keys.split("|")]
        key = next((k for k in options if combo(k) not in used), None)
        if key:
            ours.append((key, name, command))
        else:
            busy.append(f"{options[0].title().replace(' ', '')} ({name.split(': ')[1]})")
    return ours, busy


def snippet(keys):
    q = json.dumps
    return "\n".join([
        "-- Chameleon Shell: starts it with Hyprland and gives it keys. Written once by install.sh; change what you like.",
        "local keys = {",
        *(f"    {{ {q(c)}, {q(d)}, {q(cmd)} }}," for c, d, cmd in keys),
        "}", "local commands = {}", "for _, k in ipairs(keys) do", "    commands[k[2]] = k[3]",
        "    hl.bind(k[1], hl.dsp.exec_cmd(k[3]), { description = k[2] })", "end",
        "-- the Command Deck (All keys, Enter) runs a key by its description",
        "chameleon_run_bind = chameleon_run_bind or function(description)",
        "    if commands[description] then hl.exec_cmd(commands[description]) end", "end", "",
        'hl.on("hyprland.start", function()', *(f"    hl.exec_cmd({q(c)})" for c in START), "end)", "",
        "-- written by the shell: the wallpaper's colours, and Settings > Windows. They may not exist yet",
        'pcall(dofile, os.getenv("HOME") .. "/.config/hypr/chameleon-colors.lua")',
        'pcall(dofile, os.getenv("HOME") .. "/.config/hypr/chameleon-runtime.lua")']) + "\n"


def hypr_add():
    if status() != "new":
        return
    if not MAIN.is_file():
        if (HYPR / "hyprland.conf").is_file():
            sys.exit("Your Hyprland configuration is a hyprland.conf, which Hyprland 0.57 and later no longer read. "
                     "Move it to hyprland.lua first (https://hypr.land/news/26_lua/), then run the installer again.")
        if not EXAMPLE.is_file():
            sys.exit("There is no Hyprland configuration yet. Start Hyprland once, then run the installer again.")
        write(MAIN, EXAMPLE.read_text())
        print("Started a Hyprland configuration from Hyprland's own example.")
    ours, busy = free(taken())
    target = HYPR / "chameleon.lua"
    fresh = not target.exists()
    if fresh:
        write(target, snippet(ours))
    append(MAIN, f"\n{HOOK}\n")
    print(f"Hyprland starts the shell. Its keys are in {target}")
    if fresh and busy:
        print("Already yours, so not used for the shell: " + ", ".join(busy))
    bars = sorted({m for path in config_files() for line in code(path) if "exec_cmd" in line
                   for m in re.findall(r"\b(waybar|hyprpanel|ags|eww|mako|dunst|swaync|hyprpaper|swaybg)\b", line)})
    if bars:
        print("[!] Your configuration also starts " + ", ".join(bars) + ". The shell does that job; take them out if they get in its way.")


def hypr_remove():
    for path in config_files():
        text = path.read_text(errors="surrogateescape")
        kept = "".join(line for line in text.splitlines(keepends=True) if MARK not in line)
        if kept != text:
            write(path, kept.rstrip("\n") + "\n")
            print(f"Took the shell out of {path}")


# ── Matugen ───────────────────────────────────────────────────────────────────────────────────────────────────────
MATUGEN = HOME / ".config/matugen/config.toml"
BEGIN, END = f"# Chameleon Shell, {MARK}", "# end of Chameleon Shell"


def matugen_status():
    if not MATUGEN.is_file():
        return "new"
    text = MATUGEN.read_text()
    try:
        have = tomllib.loads(text).get("templates", {})
    except tomllib.TOMLDecodeError:
        return "invalid"
    if BEGIN in text:
        return "ours"
    return "own" if "chameleon" in have else "new"


def matugen_add():
    text = MATUGEN.read_text() if MATUGEN.is_file() else ""
    try:
        have = tomllib.loads(text).get("templates", {})
    except tomllib.TOMLDecodeError as error:
        sys.exit(f"[!] {MATUGEN} has a mistake in it, so it was left alone: {error}")
    blocks = []
    if "chameleon" not in have:
        blocks.append(("chameleon", "chameleon.json", "~/.cache/matugen/chameleon.json", None))
    if "hyprland" not in have and (HYPR / "chameleon.lua").is_file():
        blocks.append(("hyprland", "hypr-colors.lua", "~/.config/hypr/chameleon-colors.lua",
                       """hyprctl eval 'pcall(dofile, os.getenv("HOME") .. "/.config/hypr/chameleon-colors.lua")'"""))
    if not blocks:
        print("Matugen already colours the shell.")
        return
    out = [BEGIN]
    for name, source, target, hook in blocks:
        out += [f"[templates.{name}]", f'input_path = "{SHELL}/matugen/{source}"', f'output_path = "{target}"']
        out += [f"post_hook = {json.dumps(hook)}"] if hook else []
    added = "\n" + "\n".join([*out, END]) + "\n"
    try:
        tomllib.loads(text + "\n" + added)
    except tomllib.TOMLDecodeError as error:      # for example "templates = {…}" on one line, which cannot be added to
        sys.exit(f"[!] {MATUGEN} could not be added to, so it was left alone: {error}")
    if MATUGEN.is_file():
        append(MATUGEN, added)
    else:
        write(MATUGEN, "[config]\n" + added)
    print("Matugen colours the shell from the wallpaper.")


def matugen_remove():
    if MATUGEN.is_file():
        text = MATUGEN.read_text()
        kept = re.sub(rf"\n?{re.escape(BEGIN)}\n.*?{re.escape(END)}\n", "", text, flags=re.S)
        if kept != text:
            write(MATUGEN, kept)
            print(f"Took the shell out of {MATUGEN}")


ACTIONS = {
    ("hypr", "status"): lambda: print(status()), ("hypr", "add"): hypr_add, ("hypr", "remove"): hypr_remove,
    ("matugen", "status"): lambda: print(matugen_status()), ("matugen", "add"): matugen_add, ("matugen", "remove"): matugen_remove,
}
if __name__ == "__main__":
    action = ACTIONS.get(tuple(sys.argv[1:]))
    if not action:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    action()
