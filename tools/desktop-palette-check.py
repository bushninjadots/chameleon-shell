#!/usr/bin/env python3
"""Exercise real Matugen templates, Theme.qml and desktop exports with an isolated home."""
import json
import os
from pathlib import Path
import re
import runpy
import subprocess
import tempfile
import tomllib
import shutil
import sys

# exit 77 with "SKIP <reason>": this machine lacks something, see tools/check-env.mjs
for program in ('qs', 'matugen'):
    if not shutil.which(program):
        print("SKIP " + program + " is not installed")
        sys.exit(77)

export = runpy.run_path(str(Path(__file__).with_name("desktop-palette.py")))
root = export["ROOT"]


def luminance(rgb):
    def linear(n):
        c = n / 255
        return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
    return sum(linear(n) * w for n, w in zip(bytes.fromhex(rgb[1:]), (.2126, .7152, .0722)))


def check(tmp, mode, seed):
    env = dict(LANG="C.UTF-8", HOME=str(tmp), PATH=os.environ["PATH"], XDG_RUNTIME_DIR=str(tmp),
               QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
               DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent")
    config = '[config]\nreload_apps = false\n[config.custom_colors]\nnominal = "#B8FF2C"\nwarning = "#FFB800"\n'
    for name, template in {"chameleon": "matugen/chameleon.json", **export["TEMPLATES"]}.items():
        config += f'[templates.{name}]\ninput_path = "{root / template}"\noutput_path = "{tmp / name}"\n'
    cfg = tmp / "config.toml"
    cfg.write_text(config)
    subprocess.run(["matugen", "-c", str(cfg), "-m", mode, "-q", "color", "hex", seed], env=env, check=True)
    for sub in ("services", "components", "modules", "presets"):
        (tmp / sub).symlink_to(root / sub)
    (tmp / "state").mkdir()
    (tmp / "state/theme.json").write_text(json.dumps(dict(source="matugen", mode=mode, palette="oklch",
        matugenPath=str(tmp / "chameleon"), hsl=dict(hue=0, saturation=.55, contrast=.18))))
    (tmp / "shell.qml").write_text('''import QtQuick
import Quickshell
import qs.services
import "services/wallpaper"
import "services/theme/Oklch.js" as OK
ShellRoot {
    property bool ready: Theme.settled
    DesktopPalette { id: desktop; toolDir: ""; available: false }
    Timer {
        interval: 600; running: true
        onTriggered: {
            if (Theme.settled && Theme.fromMatugen && Theme.okPalette) {
                for (const style of OK.STYLES) {
                    ShellState.set("theme", "colorStyle", style)
                    console.log("EXPORT", Theme.isLight ? "light" : "dark", Theme.colorStyle, JSON.stringify(desktop.colors()))
                }
            }
            Qt.quit()
        }
    }
}''')
    run = subprocess.run(["qs", "--no-color", "-p", str(tmp)], env=env, cwd=tmp, text=True,
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=10)
    matches = re.findall("EXPORT " + mode + r" (\w+) (\{.*\})", run.stdout)
    assert len(dict(matches)) == 6 and "WARN scene:" not in run.stdout, run.stdout[-1800:]
    assert len({raw for style, raw in matches}) == 6
    for style, raw in matches:
        colors = json.loads(raw)
        assert colors["secondary"] != colors["muted"] and colors["tertiary"] != colors["nominal"], colors
        assert luminance(colors["base"]) < luminance(colors["surface"]) < luminance(colors["elevated"]), colors
        for key in ("text", "muted", "signal", "secondary", "tertiary", "nominal", "warning"):
            for bg in ("base", "surface", "elevated"):
                a, b = sorted([luminance(colors[key]), luminance(colors[bg])])
                assert (b + .05) / (a + .05) >= 4.5, (key, bg, colors)
    colors = json.loads(dict(matches)["original"])
    ansi = (tmp / "kitty").read_text().split("color0  ")[1]
    (tmp / "zen").rename(tmp / "profile.css")
    (tmp / "zen").symlink_to(tmp / "profile.css")
    data = tomllib.loads(config)
    assert export["apply"](data, colors) == set(export["TEMPLATES"])
    assert not export["apply"](data, colors)
    assert (tmp / "zen").is_symlink()
    assert (tmp / "kitty").read_text().endswith(ansi)
    for app in export["TEMPLATES"]:
        rendered = (tmp / app).read_text()
        assert colors["signal"][1:] in rendered, app
        assert colors["base"][1:] in rendered, app
    assert tomllib.loads((tmp / "hyprfm").read_text())["colors"]["accent"] == colors["signal"]
    assert 'active_border = "rgba(' + colors["signal"][1:] + 'ee)"' in (tmp / "hyprland").read_text()
    print("PASS", mode, seed, colors["base"], colors["signal"])


for variant in ("dark", "light"):
    for source in ("#4285f4", "#fc6030", "#31b765"):
        with tempfile.TemporaryDirectory() as folder:
            check(Path(folder), variant, source)
