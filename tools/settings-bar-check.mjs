#!/usr/bin/env node
// settings-bar-check — offscreen smoke for SYS.CFG section navigation (settings IA waves 1-2): BAR opens on SURFACE,
// chips switch sections one at a time, the skin follows the bar style, a themed style trims BAR to SURFACE + CLOCK,
// penBar geometry writes, CLASSIC restores; STYLE has five sections (+ LAB with ADVANCED) and reveal() opens one.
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
    writeFileSync(join(shellDir, "shell.qml"), "import QtQuick\nimport QtQuick.Layouts\nimport Quickshell\nimport qs.services\nimport qs.modules.customizer\nimport qs.modules.customizer.pen\n\nShellRoot {\n    id: root\n    function fail(m) { console.log(\"CHECK_FAIL \" + m); Qt.quit() }\n    QtObject {\n        id: ctx\n        readonly property string barId: \"top\"\n        readonly property var screenNow: Quickshell.screens[0]\n        property int risks: 0\n        property var sections: ({})\n        function sectionOf(t) { return sections[t] || \"\" }\n        function showSection(t, s) { const m = Object.assign({}, sections); m[t] = s; sections = m }\n        function risky(text, apply) { apply(); risks++ }\n        function g(key) { return ShellState.barValue(barId, key) }\n        function setG(key, v) { ShellState.set(\"geometry\", \"global.\" + key, v) }\n        function bar() { return ShellState.bar(barId) }\n        function setBar(key, v) { ShellState.set(\"layout\", \"bars.\" + barId + \".\" + key, v) }\n    }\n    FloatingWindow {\n        implicitWidth: 420; implicitHeight: 900; visible: true\n        Flickable {\n            anchors.fill: parent; contentHeight: col.implicitHeight\n            ColumnLayout {\n                id: col\n                width: 400\n                BarDecalsTab { id: tab; ctx: ctx }\n                StyleTab { id: style; ctx: ctx }\n            }\n        }\n        Timer {\n            interval: 600; running: true\n            function kids(item, pred) { for (const c of item.children) if (pred(c)) return c; return null }\n            function section(item, s) { return kids(item, c => c.settingsSection === s) }\n            function chips(item) { return kids(item, c => c.tabId !== undefined && c.options !== undefined && c.current !== undefined) }\n            onTriggered: {\n                const bc = chips(tab), sc = chips(style)\n                if (!bc || !sc) return root.fail(\"section chips missing\")\n                if (bc.options.length !== 4 || bc.current !== \"surface\") return root.fail(\"bar chips \" + bc.options.length + \" \" + bc.current)\n                const surfSec = section(tab, \"surface\"), app = section(tab, \"appearance\")\n                if (!surfSec.visible || app.visible) return root.fail(\"only SURFACE should show first\")\n                const surf = surfSec.children[0]\n                if (!surf || surf.title !== \"Bar surface\") return root.fail(\"BarSurfaceCard missing: \" + (surf ? surf.title : \"none\"))\n                bc.pick(\"appearance\")\n                if (!app.visible || surfSec.visible) return root.fail(\"APPEARANCE did not open\")\n                surf.setStyle(\"faultline\")\n                if (ShellState.layout.barStyle !== \"faultline\" || ShellState.layout.skin !== \"faultline\") return root.fail(\"skin does not follow style: \" + ShellState.layout.skin)\n                if (ShellState.bar(\"top\").enabled !== false) return root.fail(\"classic top bar not hidden\")\n                if (bc.options.length !== 2 || bc.current !== \"surface\" || !surfSec.visible) return root.fail(\"themed chips should be SURFACE+CLOCK and fall back to SURFACE: \" + bc.options.length + \" \" + bc.current)\n                surf.put(\"t\", \"penBar.height\", 60)\n                if (ShellState.layout.penBar.height !== 60) return root.fail(\"penBar.height not written\")\n                surf.setStyle(\"classic\")\n                if (ShellState.layout.skin !== \"none\" || ShellState.bar(\"top\").enabled !== true || bc.options.length !== 4) return root.fail(\"classic not restored\")\n                if (sc.options.length !== 5 || sc.current !== \"colour\") return root.fail(\"style chips \" + sc.options.length + \" \" + sc.current)\n                Ui.settingsAdvanced = true\n                if (sc.options.length !== 6) return root.fail(\"LAB chip missing with ADVANCED\")\n                const motion = section(style, \"motion\")\n                if (motion.visible) return root.fail(\"motion open early\")\n                motion.reveal()\n                if (!motion.visible || section(style, \"colour\").visible) return root.fail(\"reveal() did not open MOTION\")\n                if (motion.children[0].title !== \"Motion\") return root.fail(\"merged motion card: \" + motion.children[0].title)\n                console.log(\"CHECK_OK settings-bar risks=\" + ctx.risks)\n                Qt.quit()\n            }\n        }\n    }\n}\n")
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
