#!/usr/bin/env python3
"""starter.py — what somebody who just installed the shell sees first. install.sh runs it, once, on a new download only.

  starter.py setup       the bar (Rounded Islands with a launcher, the battery and the user's own browser, files and
                         terminal pinned) and the shell's three wallpapers in ~/Pictures/Wallpapers
  starter.py wallpaper   show the first wallpaper and take the colours from it, once: later calls do nothing

Neither touches settings, pictures or a wallpaper that are already there.
"""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

HOME = Path.home()
SHELL = Path(__file__).resolve().parent.parent
STATE = HOME / ".local/state/chameleon"
WALLS = HOME / "Pictures/Wallpapers"
FIRST = STATE / "first-wallpaper"          # there until the first wallpaper has been shown
PRESET = "rounded-islands"
TERMINALS = ("kitty", "foot", "com.mitchellh.ghostty", "Alacritty", "org.wezfurlong.wezterm", "org.gnome.Ptyxis", "org.kde.konsole")
FILES = ("org.kde.dolphin", "org.gnome.Nautilus", "thunar", "nemo", "pcmanfm-qt", "pcmanfm")
BROWSERS = ("firefox", "zen", "zen-browser", "chromium", "google-chrome", "brave-browser", "librewolf", "vivaldi-stable")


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


def setup():
    state = SHELL / "state"
    if not any(state.glob("*.json")):
        preset = json.loads((SHELL / "presets" / f"{PRESET}.json").read_text())
        bar = preset["layout"]["bars"]["top"]
        bar["left"] = ["launcher", "workspaces", "pinned"]
        bar["right"] = ["tray", "net", "volume", "battery", "notifications", "settings"]
        preset["layout"]["pinnedApps"] = pins()
        state.mkdir(exist_ok=True)
        for name in ("layout", "geometry"):
            (state / f"{name}.json").write_text(json.dumps(preset[name], indent=2) + "\n")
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


if __name__ == "__main__":
    action = {"setup": setup, "wallpaper": wallpaper}.get(" ".join(sys.argv[1:]))
    if not action:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    action()
