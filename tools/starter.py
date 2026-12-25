#!/usr/bin/env python3
"""starter.py — what somebody who just installed the shell sees first. install.sh runs it, once, on a new download only.

  starter.py setup       the bar and the shell's three wallpapers in ~/Pictures/Wallpapers. The bar reads from left to right:
                         where to go (search, workspaces, the user's own browser, files and terminal), what is on
                         (control centre, date and time, music), how the computer is (network, sound, battery, messages)
  starter.py radio       the pirate radio was installed as well, so its button goes on the bar
  starter.py wallpaper   show the first wallpaper and take the colours from it, once: later calls do nothing
  starter.py welcome     once the shell runs, say which keys open what; once, like the wallpaper
  starter.py first       wallpaper, then welcome: what Hyprland's start runs

Neither touches settings, pictures or a wallpaper that are already there.
"""
import json
import locale
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

HOME = Path.home()
SHELL = Path(__file__).resolve().parent.parent
STATE = HOME / ".local/state/chameleon"
WALLS = HOME / "Pictures/Wallpapers"
FIRST = STATE / "first-wallpaper"          # there until the first wallpaper has been shown
WELCOME = STATE / "welcome"                # there until the keys have been shown
PRESET = "rounded-islands"
TERMINALS = ("kitty", "foot", "com.mitchellh.ghostty", "Alacritty", "org.wezfurlong.wezterm", "org.gnome.Ptyxis", "org.kde.konsole")
FILES = ("org.kde.dolphin", "org.gnome.Nautilus", "thunar", "nemo", "pcmanfm-qt", "pcmanfm")
BROWSERS = ("firefox", "zen", "zen-browser", "chromium", "google-chrome", "brave-browser", "librewolf", "vivaldi-stable")
GAMES = ("steam", "com.valvesoftware.Steam", "net.lutris.Lutris", "com.heroicgameslauncher.hgl", "heroic", "org.prismlauncher.PrismLauncher")


def installed(app):
    data = os.environ.get("XDG_DATA_HOME") or str(HOME / ".local/share")
    dirs = [data, *(os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":"),
            data + "/flatpak/exports/share", "/var/lib/flatpak/exports/share"]
    return any((Path(d) / "applications" / f"{app}.desktop").is_file() for d in dirs if d)


def default_app(kind):
    try:
        out = subprocess.run(["xdg-mime", "query", "default", kind], capture_output=True, text=True, timeout=5).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""
    return out.removesuffix(".desktop")


def pins():
    folders = default_app("inode/directory")      # often an editor or a terminal's helper, so only a known file manager counts
    rows = ((default_app("x-scheme-handler/https"), *BROWSERS), (*(f for f in FILES if f == folders), *FILES), TERMINALS)
    found = [next((app for app in row if app and installed(app)), "") for row in rows]
    return [app for app in dict.fromkeys(found) if app]


def clock():
    """The day and the time, in 12 or 24 hours as the user's language has it."""
    try:
        locale.setlocale(locale.LC_TIME, "")
        twelve = any(code in locale.nl_langinfo(locale.T_FMT) for code in ("%r", "%I", "%l", "%p"))
    except locale.Error:
        twelve = False
    return "ddd d MMM  h:mm AP" if twelve else "ddd d MMM  HH:mm"


def setup():
    state = SHELL / "state"
    if not any(state.glob("*.json")):
        preset = json.loads((SHELL / "presets" / f"{PRESET}.json").read_text())
        bar = preset["layout"]["bars"]["top"]
        bar["left"] = ["launcher", "workspaces", "pinned"] + ["games"] * any(map(installed, GAMES))
        bar["center"] = ["bento", "clock", "player"]
        bar["right"] = ["tray", "net", "volume", "battery", "notifications", "settings"]
        # the shell puts a gamepad and a radio on the bar by itself; here they come only with something to open
        preset["layout"].update(pinnedApps=pins(), clockFormat=clock(), games={"placed": True}, radio={"placed": True},
                                moduleOverrides={"top.center.bento": {"density": "icon"}, "top.center.player": {"density": "icon"}})
        state.mkdir(exist_ok=True)
        for name in ("layout", "geometry"):
            (state / f"{name}.json").write_text(json.dumps(preset[name], indent=2) + "\n")
        STATE.mkdir(parents=True, exist_ok=True)
        WELCOME.touch()
    WALLS.mkdir(parents=True, exist_ok=True)
    empty = not any(WALLS.iterdir())
    for picture in sorted((SHELL / "presets/wallpapers").glob("*.jpg")):
        target = WALLS / f"chameleon-{picture.name}"
        if not target.exists():
            shutil.copyfile(picture, target)
    # a wallpaper the user already has on the screen, or a folder of their own to choose from, comes first
    if empty and not (STATE / "wallpaper").exists():
        STATE.mkdir(parents=True, exist_ok=True)
        FIRST.write_text(str(WALLS / "chameleon-ember.jpg"))


def radio():
    path = SHELL / "state/layout.json"
    layout = json.loads(path.read_text())
    layout["radio"] = {**layout.get("radio", {}), "placed": False}      # the shell places it when it starts
    path.write_text(json.dumps(layout, indent=2) + "\n")


def wallpaper():
    if not FIRST.is_file():
        return
    picture = FIRST.read_text()
    if (STATE / "wallpaper").exists() or not Path(picture).is_file():
        FIRST.unlink()
        return
    for _ in range(20):      # awww-daemon has only just been started
        if subprocess.run(["awww", "query"], capture_output=True).returncode == 0:
            break
        time.sleep(0.5)
    else:
        sys.exit("[!] awww-daemon is not running, so the first wallpaper waits for the next login")
    subprocess.run([str(SHELL / "tools/apply-wallpaper.sh"), picture, "scheme-tonal-spot", "1", "fade"], check=True, stdout=subprocess.DEVNULL)
    FIRST.unlink()


def welcome():
    if not WELCOME.is_file():
        return
    try:
        rows = re.findall(r'\{ "([^"]+)", "Shell: ([^"]+)"', (HOME / ".config/hypr/chameleon.lua").read_text())
    except OSError:
        rows = []
    keys = {name: key.replace(" ", "").title() for key, name in rows}
    says = (("Launcher", "finds apps and files"), ("Control centre", "opens the control centre"), ("All keys", "shows every key"))
    lines = [f"{keys[name]} {what}" for name, what in says if name in keys] or ["The magnifier on the bar finds apps and files"]
    for _ in range(30):      # the shell shows the message itself, so it has to be up
        if subprocess.run(["qs", "ipc", "-p", str(SHELL), "show"], capture_output=True).returncode == 0:
            break
        time.sleep(0.5)
    else:
        return
    time.sleep(2)
    subprocess.run(["notify-send", "-a", "Chameleon", "-t", "20000", "Welcome to Chameleon Shell", "\n".join(lines)], check=True)
    WELCOME.unlink()


def first():
    wallpaper()
    welcome()


if __name__ == "__main__":
    action = {f.__name__: f for f in (setup, radio, wallpaper, welcome, first)}.get(" ".join(sys.argv[1:]))
    if not action:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    action()
