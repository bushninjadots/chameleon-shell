#!/usr/bin/env node
// settings-bar-check — offscreen smoke for SYS.CFG › BAR (wave 1 of the settings IA refactor): BarSurfaceCard is the first
// card, the skin follows the bar style, a themed style hides the classic-bar cards (they would edit a hidden bar) and
// writes penBar geometry, and CLASSIC brings everything back.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0

const dir = mkdtempSync(join(tmpdir(), "settings-bar-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), "import QtQuick\nimport QtQuick.Layouts\nimport Quickshell\nimport qs.services\nimport qs.modules.customizer\n\nShellRoot {\n    id: root\n    function fail(m) { console.log(\"CHECK_FAIL \" + m); Qt.quit() }\n    QtObject {\n        id: ctx\n        readonly property string barId: \"top\"\n        readonly property var screenNow: Quickshell.screens[0]\n        property int risks: 0\n        function risky(text, apply) { apply(); risks++ }\n        function g(key) { return ShellState.barValue(barId, key) }\n        function setG(key, v) { ShellState.set(\"geometry\", \"global.\" + key, v) }\n        function bar() { return ShellState.bar(barId) }\n        function setBar(key, v) { ShellState.set(\"layout\", \"bars.\" + barId + \".\" + key, v) }\n    }\n    FloatingWindow {\n        implicitWidth: 420; implicitHeight: 900; visible: true\n        Flickable {\n            anchors.fill: parent; contentHeight: col.implicitHeight\n            ColumnLayout {\n                id: col\n                width: 400\n                BarDecalsTab { id: tab; ctx: ctx }\n            }\n        }\n        Timer {\n            interval: 600; running: true\n            function shown() { let n = 0; for (const c of tab.children) if (c.visible) n++; return n }\n            onTriggered: {\n                const surf = tab.children[0]\n                if (!surf || surf.title !== \"Bar surface\") return root.fail(\"BarSurfaceCard is not first: \" + (surf ? surf.title : \"none\"))\n                if (!tab.classicBar) return root.fail(\"default should be classic\")\n                const classicCount = shown()\n                surf.setStyle(\"faultline\")\n                if (ShellState.layout.barStyle !== \"faultline\" || ShellState.layout.skin !== \"faultline\") return root.fail(\"skin does not follow style: \" + ShellState.layout.skin)\n                if (ShellState.bar(\"top\").enabled !== false) return root.fail(\"classic top bar not hidden\")\n                if (tab.classicBar) return root.fail(\"classicBar still true\")\n                const themedCount = shown()\n                if (!(themedCount < classicCount)) return root.fail(\"classic cards not hidden \" + classicCount + \"/\" + themedCount)\n                surf.put(\"t\", \"penBar.height\", 60)\n                if (ShellState.layout.penBar.height !== 60) return root.fail(\"penBar.height not written\")\n                surf.setStyle(\"classic\")\n                if (ShellState.layout.skin !== \"none\" || ShellState.bar(\"top\").enabled !== true || shown() !== classicCount) return root.fail(\"classic not restored\")\n                console.log(\"CHECK_OK settings-bar classic=\" + classicCount + \" themed=\" + themedCount)\n                Qt.quit()\n            }\n        }\n    }\n}\n")
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 25000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|qml)|ERROR|WARN scene:/i.test(l))
    const pass = out.includes("CHECK_OK settings-bar") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL settings-bar smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-30) }, null, 1)) }
    else console.log("PASS settings-bar smoke")
    if (process.env.SETTINGS_BAR_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
