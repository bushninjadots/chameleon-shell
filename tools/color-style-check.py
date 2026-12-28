#!/usr/bin/env python3
"""Render the actual style picker and all six bordered and borderless samples in an isolated Quickshell."""
from pathlib import Path
import json
import os
import re
import subprocess
import sys
import tempfile
import shutil

# exit 77 with "SKIP <reason>": this machine lacks something, see tools/check-env.mjs
try:
    from PIL import Image
except ImportError:
    print("SKIP Pillow (python3-pil) is not installed")
    sys.exit(77)
for program in ('qs',):
    if not shutil.which(program):
        print("SKIP " + program + " is not installed")
        sys.exit(77)

root = Path(__file__).resolve().parents[1]
scene = '''import QtQuick
import Quickshell
import qs.services
import qs.components
import qs.modules.customizer
import "services/theme/Oklch.js" as OK
ShellRoot {
    FloatingWindow {
        id: win
        visible: true
        implicitWidth: 472 + card.width + 18; implicitHeight: 760
        Rectangle { id: canvas; anchors.fill: parent; color: Theme.base
        Column {
            x: 16; y: 12; spacing: 4
            Repeater {
                model: OK.STYLES
                Column {
                    required property string modelData
                    Text { text: parent.modelData.toUpperCase(); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeLg }
                    ColorStylePreview { width: 440; styleName: parent.modelData; optics: "liquid" }
                }
            }
        }
        ThemeTab { visible: false; width: 420; ctx: ({ activeBorderRole: "signal", inactiveBorderRole: "muted" }) }
        ColorStyleCard { id: card; x: 472; y: 24; width: Number(Quickshell.env("CARD_WIDTH")); draft: "holographic" }   // glass optics has one control: THEME › SHAPE › Glass
        Column {
            id: samples
            x: card.x; y: card.y + card.height + 16; spacing: 8
            Repeater {
                model: ["gradient", "glass", "tinted"]
                AdaptiveContainer {
                    id: strip
                    required property string modelData
                    width: card.width; height: 34; radius: 10
                    fillMode: modelData; borderMode: "none"; panelOpacity: 0.8
                    finishStyle: "holographic"; optics: "liquid"
                    sheenA: Theme.q(Theme.stylePlan("holographic").accents.primary || Theme.signal)
                    sheenB: Theme.q(Theme.stylePlan("holographic").accents.secondary || Theme.signal)
                    sheenC: Theme.q(Theme.stylePlan("holographic").accents.tertiary || Theme.signal)
                    Text {
                        anchors.centerIn: parent
                        color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeMd
                        text: strip.modelData.toUpperCase()
                    }
                }
            }
        }
        AdaptiveContainer {
            id: probe
            x: 480; y: 580; width: 380; height: 40
            borderMode: "none"; borderSize: 2; fillMode: "tinted"; optics: "liquid"
            prismRim: true; prismBevel: true
            refractScreen: Qt.size(910, 760)
        }
        Timer {
            interval: 400; running: true
            onTriggered: WallpaperService.current = Quickshell.env("TEST_WALL")
        }
        Timer {
            interval: 1200; running: true
            onTriggered: {
                if (!Theme.fromMatugen || !card.dirty || Theme.colorStyle !== "original" || !probe.liquid || probe.edged)
                    { console.error("preview changed live state or border"); Qt.exit(1); return }
                probe.borderMode = "hairline"; probe.borderSize = 0
                if (probe.edged) { Qt.exit(1); return }
                probe.fillMode = "none"
                if (probe.liquid || probe.hasSheen) { Qt.exit(1); return }
                probe.visible = false
                console.log("STRIPS", samples.x, samples.y, card.width)
                canvas.grabToImage(result => {
                    if (!result.saveToFile(Quickshell.env("SHOT"))) { Qt.exit(1); return }
                    card.applyDraft()
                    if (Theme.colorStyle !== "holographic" || card.dirty)
                        { console.error("apply failed"); Qt.exit(1); return }
                    console.log("PREVIEW_OK")
                    Qt.quit()
                })
            }
        }
    }
    }
}'''
with tempfile.TemporaryDirectory() as folder:
    tmp = Path(folder)
    for sub in ("components", "modules", "services", "presets"):
        (tmp / sub).symlink_to(root / sub)
    (tmp / "state").mkdir()
    env = dict(PATH=os.environ["PATH"], HOME=folder, LANG="C.UTF-8", XDG_RUNTIME_DIR=folder,
               DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent", QT_QPA_PLATFORM="offscreen",
               QT_QUICK_BACKEND="software", SHOT=str(Path(sys.argv[1]).absolute() if len(sys.argv)>1 else tmp / "test.png"))
    wall = Path.home() / ".local/state/chameleon/wallpaper"
    env["TEST_WALL"] = os.environ.get("TEST_WALL", wall.read_text().strip() if wall.exists() else "")
    env["CARD_WIDTH"] = os.environ.get("CARD_WIDTH", "420")
    if os.environ.get("TEST_GL"):
        env.pop("QT_QUICK_BACKEND")
        env.update(QT_QPA_PLATFORM="xcb", DISPLAY=os.environ["DISPLAY"], XAUTHORITY=os.environ.get("XAUTHORITY", ""),
                   QSG_RHI_BACKEND="opengl", LIBGL_ALWAYS_SOFTWARE="1")
    palette = Path.home() / ".cache/matugen/chameleon.json"
    if not palette.is_file():
        palette = tmp / "palette.json"
        palette.write_text(json.dumps(dict(chassisBase="#111214", textPrimary="#fafafa", accentSignal="#83aaff")))
    (tmp / "state/theme.json").write_text(json.dumps(dict(source="matugen", matugenPath=str(palette), mode=os.environ.get("TEST_MODE", "dark"),
        hsl=dict(contrast=.18, saturation=.55, hue=0), reducedMotion=True)))
    (tmp / "shell.qml").write_text(scene)
    try:
        r = subprocess.run(["qs", "--no-color", "-p", folder], env=env, cwd=folder, timeout=12,
                       text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    except subprocess.TimeoutExpired as e:
        raise SystemExit((e.stdout or b"").decode()[-1500:])
    if r.returncode or "PREVIEW_OK" not in r.stdout or "WARN scene:" in r.stdout or "ERROR:" in r.stdout:
        raise SystemExit(r.stdout[-2300:])
    # Compare pixels at the same height away from the caption and corners.
    # A conventional gradient is vertical. The two spectral finishes also
    # change colour across the width, even on the software scene graph.
    match = re.search(r"STRIPS ([\d.]+) ([\d.]+) ([\d.]+)", r.stdout)
    assert match, r.stdout[-1200:]
    x, y, width = (round(float(v)) for v in match.groups())
    with Image.open(env["SHOT"]) as shot:
        for i, name in enumerate(("gradient", "glass", "tinted")):
            row = y + 17 + 42 * i
            points = [shot.getpixel((x + round(width * t), row))[:3] for t in (0.1, 0.3, 0.72, 0.9)]
            delta = max(max(ch) - min(ch) for ch in zip(*points))
            assert (delta <= 2 if i == 0 else delta >= 4), (name, points)
    print("PASS six styles, liquid, borders, glass, tinted and gradient pixels")
