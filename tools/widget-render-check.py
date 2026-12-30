#!/usr/bin/env python3
"""Render every registered desktop layout on five backdrops in a disposable software Quickshell."""
from pathlib import Path
import os
import re
import shutil
import subprocess
import tempfile
import sys

# exit 77 with "SKIP <reason>": this machine lacks something, see tools/check-env.mjs
try:
    from PIL import Image, ImageChops
except ImportError:
    print("SKIP Pillow (python3-pil) is not installed")
    sys.exit(77)
for program in ('qs',):
    if not shutil.which(program):
        print("SKIP " + program + " is not installed")
        sys.exit(77)

ROOT = Path(__file__).resolve().parents[1]
SCENE = """
import QtQuick
import Quickshell
import qs.services
import "modules/widgets"
import "services/widgets/WidgetLayoutMath.js" as WM
import "services/widgets/WidgetVisuals.js" as WV
ShellRoot {
    Window {
        id: win
        width: 1800; height: 320; visible: true
        readonly property bool full: Quickshell.env("WIDGET_RENDER_ALL") === "1"
        readonly property var layouts: WV.matrix(WM)
        readonly property int count: layouts.length * (full ? WV.VISUALS.length : 1)
        readonly property int layoutIndex: Math.floor(Math.max(0, step) / (full ? WV.VISUALS.length : 1))
        Component.onCompleted: { WallZonesService.grid = { w: 10, h: 1, cells: [0.2126,0.2126,0,0,1,1,0,1,0.08,0.44] }; ShellState.set("layout", "shadows.rise", false) }    // the pointer may lie over a tile
        property int step: -1
        readonly property var entry: layouts[layoutIndex]
        readonly property var spec: WM.specFor(entry.type)
        Rectangle {
            id: surface
            anchors.fill: parent
            color: "black"
            Repeater {
                model: 5
                delegate: Item {
                    id: tile
                    required property int index
                    x: index * 360; width: 360; height: 320
                    Rectangle {
                        anchors.fill: parent
                        color: ["red", "black", "white", "white", "#463453"][tile.index]
                        Rectangle { visible: tile.index === 3; width: 180; height: 320; color: "black" }
                        Repeater {
                            model: tile.index === 4 ? 72 : 0
                            Rectangle {
                                required property int index
                                x: index * 5; y: 0; width: 3; height: 320
                                color: Qt.hsva(index / 72, 0.6, index % 2 ? 0.9 : 0.3, 1)
                            }
                        }
                    }
                    WidgetFrame {
                        parent: surface
                        visible: win.step >= 0
                        outputName: "QA"; bounds: ({x:0, y:0, w:360, h:320}); siblings: []; editing:false
                        widgetData: ({id:"test"+tile.index, type:win.entry.type, style:win.entry.layout,
                            visual:WV.VISUALS[(Math.max(0, win.step) + tile.index) % WV.VISUALS.length],
                            fill:"frameless", tone:WM.TONES[tile.index % 3], motion:"off",
                            opacity:tile.index % 2, x:8 + 360 * tile.index, y:8, w:tile.index < 2 ? win.spec.minW : Math.min(win.spec.w,344),
                            h:tile.index < 2 ? win.spec.minH : Math.min(win.spec.h,304)})
                    }
                }
            }
        }
        Timer {
            id: next; interval: win.full ? 45 : 100; running: true
            onTriggered: surface.grabToImage(result => {
                if (!result.saveToFile(Quickshell.shellDir + "/frame" + win.step + ".png")) Qt.quit()
                console.log("CASE", win.step, win.entry.type, win.entry.layout, win.spec.minW, win.spec.minH, Math.min(win.spec.w,344), Math.min(win.spec.h,304))
                if (win.step + 1 === win.count) { console.log("DONE",win.count); Qt.quit(); return }
                win.step++
                next.restart()
            })
        }
    }
}
"""


def main():
    full = "--all" in sys.argv
    with tempfile.TemporaryDirectory(prefix="cham-render-") as tmp:
        base = Path(tmp)
        for folder in ("services", "components", "modules"):
            shutil.copytree(ROOT / folder, base / folder)
        # A silent visualizer deliberately disappears. Supply a steady spectrum
        # in the disposable scene so every face still exercises the bounds check.
        (base / "services/AudioService.qml").write_text("""pragma Singleton
import Quickshell
Singleton {
    property int spectrumUsers: 0
    readonly property var spectrum: Array.from({length: 32}, (_, i) => 0.2 + (i % 7) / 10)
}
""")
        (base / "shell.qml").write_text(SCENE)
        env = {k: v for k, v in os.environ.items() if not k.startswith(("WAYLAND_", "DISPLAY", "DBUS_", "HYPRLAND_", "XDG_"))}
        env.update(WIDGET_RENDER_ALL="1" if full else "0", HOME=tmp, XDG_RUNTIME_DIR=tmp, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                   DBUS_SESSION_BUS_ADDRESS="unix:path=" + tmp + "/no-bus")
        run = subprocess.run(["qs", "-p", tmp], env=env, cwd=tmp, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, text=True, timeout=300, check=True)
        cases, errors, expected = [], [], 0
        plain = re.sub(r"\x1b\[[0-9;]*m", "", run.stdout)      # Quickshell colours its log when FORCE_COLOR is set
        for line in plain.splitlines():
            if "qml: CASE " in line:
                cases.append(line.split("qml: CASE ")[1].split())
            if "qml: DONE " in line:
                expected = int(line.split()[-1])
            if "WARN scene:" in line or "ERROR:" in line:
                errors.append(line)
        if not expected or len(cases) != expected + 1:
            raise RuntimeError(run.stdout[-2000:])
        reference = Image.open(base / "frame-1.png").convert("RGB")
        for case in cases[1:]:
            shot = Image.open(base / ("frame" + case[0] + ".png")).convert("RGB")
            diff = ImageChops.difference(reference, shot)
            for i in range(5):
                w, h = map(int, case[-4:-2] if i < 2 else case[-2:])
                box = diff.crop((360 * i, 0, 360 * (i + 1), 320)).getbbox()
                if not box or min(box[:2]) < 12 or box[2] > w + 4 or box[3] > h + 4:
                    errors.append(f"{case[:-4]} background {i} size {w}x{h} content bounds {box}")
        if errors:
            raise SystemExit("\n".join(sorted(set(errors))[:30]))
        print(f"PASS {expected} layout samples on five backgrounds, nonempty content and unchanged outer margin")


if __name__ == "__main__":
    main()
