#!/usr/bin/env node
// qmlcn-components-check — verifies FocusRing, Kbd, ChameleonTooltip, ChameleonScrollBar, ChameleonSelect
// hygiene, stock control replacements across Chameleon, Tab path completion, and offscreen instantiation.
import assert from "node:assert/strict"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
let pass = 0
function ok(name, cond, detail) {
    assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
    pass++
}

// 1. Static hygiene for the 5 qmlcn-adapted components
for (const rel of [
    "components/FocusRing.qml",
    "components/Kbd.qml",
    "components/ChameleonTooltip.qml",
    "components/ChameleonScrollBar.qml",
    "components/ChameleonSelect.qml"
]) {
    const src = readFileSync(join(root, rel), "utf8")
    ok(`${rel} has zero hardcoded hex colors`, !/#[0-9A-Fa-f]{3,8}\b/.test(src))
    ok(`${rel} has zero literal font.pixelSize`, !/font\.pixelSize\s*:\s*\d/.test(src))
    ok(`${rel} uses qs.services Theme tokens`, src.includes("import qs.services"))
}
for (const rel of ["components/FocusRing.qml", "components/ChameleonTooltip.qml", "components/ChameleonScrollBar.qml", "components/ChameleonSelect.qml"]) {
    const src = readFileSync(join(root, rel), "utf8")
    ok(`${rel} scales motion via Theme.animMs`, src.includes("Theme.animMs("))
}

// 2. Replacement coverage checks (no leftover unstyled Controls in updated modules)
for (const rel of ["modules/bento/cards/MediaCard.qml", "modules/island/ShardPlayerCard.qml"]) {
    const src = readFileSync(join(root, rel), "utf8")
    ok(`${rel} uses ChameleonSelect`, src.includes("ChameleonSelect {") && !src.includes("Controls.ComboBox"))
}
for (const rel of ["modules/customizer/CustomizerChoice.qml", "modules/bar/BarTip.qml"]) {   // every bar module hints through BarTip
    const src = readFileSync(join(root, rel), "utf8")
    ok(`${rel} uses ChameleonTooltip`, src.includes("ChameleonTooltip {") && !src.includes("Controls.ToolTip"))
}
for (const rel of ["modules/customizer/SettingsPanel.qml", "modules/customizer/pen/PenTokensCard.qml", "modules/deck/DeckInspector.qml"]) {
    const src = readFileSync(join(root, rel), "utf8")
    ok(`${rel} uses ChameleonScrollBar`, src.includes("ChameleonScrollBar {") && !src.includes("Controls.ScrollBar {"))
}

// 3. Tab folder path completion wiring
ok("Launcher.qml defines completeActivePath", readFileSync(join(root, "modules/Launcher.qml"), "utf8").includes("function completeActivePath()"))
ok("InkformStage.qml calls completeActivePath & renders Kbd chips",
    readFileSync(join(root, "modules/launcher/InkformStage.qml"), "utf8").includes("completeActivePath")
    && readFileSync(join(root, "modules/launcher/InkformStage.qml"), "utf8").includes("Kbd {"))
ok("LauncherWindow.qml calls completeActivePath", readFileSync(join(root, "modules/launcher/LauncherWindow.qml"), "utf8").includes("completeActivePath"))

// 4. Offscreen Quickshell smoke test instantiating all 5 components + popup open
const dir = mkdtempSync(join(tmpdir(), "qmlcn-check-"))
try {
    const shellDir = join(dir, "shell")
    const rt = join(dir, "rt")
    const st = join(dir, "st")
    mkdirSync(shellDir, { recursive: true })
    mkdirSync(rt, { recursive: true })
    mkdirSync(st, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) {
        symlinkSync(join(root, sub), join(shellDir, sub))
    }

    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import qs.services
import qs.components

ShellRoot {
    FloatingWindow {
        implicitWidth: 360
        implicitHeight: 280
        visible: true

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            ChameleonSelect {
                id: sel
                width: 200
                model: ["Auto · Firefox", "Spotify", "mpv"]
                currentIndex: 1
            }

            Rectangle {
                id: btn
                width: 120; height: 28; color: Theme.surface
                FocusRing { shown: true; controlRadius: 3 }
                ChameleonTooltip { id: tip; text: "Shortcut"; visible: true }
            }

            Kbd { id: kbd; text: "ALT+↵" }

            Flickable {
                width: 200; height: 80; contentWidth: 200; contentHeight: 220; clip: true
                Controls.ScrollBar.vertical: ChameleonScrollBar { id: sb }
                Rectangle { width: 200; height: 220; color: Theme.elevated }
            }
        }

        Timer {
            interval: 350; running: true
            onTriggered: {
                sel.popup.open()
                Qt.callLater(() => {
                    if (sel.count !== 3 || kbd.text !== "ALT+↵" || !sel.popup.visible) {
                        console.log("CHECK_FAIL invalid component state")
                    } else {
                        console.log("CHECK_OK qmlcn-components")
                    }
                    Qt.quit()
                })
            }
        }
    }
}
`)

    const env = Object.assign({}, process.env, {
        QT_QPA_PLATFORM: "offscreen",
        XDG_RUNTIME_DIR: rt,
        XDG_STATE_HOME: st,
        HOME: dir
    })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE

    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 20000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l =>
        !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks|brightnessctl)/.test(l)
        && /(WARN|ERROR).*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|WARN scene:/i.test(l)
    )
    ok("offscreen qmlcn components smoke exits 0 with CHECK_OK and zero warnings",
        res.status === 0 && out.includes("CHECK_OK qmlcn-components") && !out.includes("CHECK_FAIL") && bad.length === 0,
        { status: res.status, bad, tail: out.split("\n").slice(-20) })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(`qmlcn-components-check: ${pass}/${pass} checks passed`)
