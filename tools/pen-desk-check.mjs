#!/usr/bin/env node
// pen-desk-check — the plain desktop widgets (modules/desk, pen.dev sandbox widgets.js). Static part: every modules/desk
// QML file stays under the 350-line ceiling, has no hex colours, literal font sizes, literal durations or shell-outs;
// DeskWidgets is a click-through Bottom-layer PanelWindow placed by layout.deskWidgets.x / .y and PenSurfaces hosts it
// per screen only while deskWidgets.enabled is true and deskHud is not. Smoke part: mounts DeskWidgetsContent
// offscreen, checks the clock / date / sparkline fill from real services and that SystemStats is held only while it is
// visible; fails on any QML warning / TypeError / ReferenceError / "is not a type".
//   PEN_DESK_SHOT=/path/desk.png saves a screenshot.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync, readdirSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (cond, msg) => { if (!cond) { failed++; console.log("FAIL " + msg) } }

// ---- static ----
const deskDir = join(root, "modules/desk")
const files = readdirSync(deskDir).filter(n => n.endsWith(".qml"))
ok(files.includes("DeskWidgets.qml") && files.includes("DeskWidgetsContent.qml"), "modules/desk is missing DeskWidgets / DeskWidgetsContent")
for (const f of files) {
    const src = readFileSync(join(deskDir, f), "utf8")
    const code = src.replace(/\/\/.*$/gm, "")
    ok(src.split("\n").length <= 351, f + " is over 350 lines")
    ok(!/#[0-9a-fA-F]{3,8}\b/.test(code), f + " has a hex colour")
    ok(!/pixelSize:\s*\d/.test(code), f + " has a literal font size")
    ok(!/duration:\s*\d/.test(code), f + " has a duration not routed through Theme.animMs()")
    if (/Repeater|delegate:/.test(src)) ok(/pragma ComponentBehavior: Bound/.test(src), f + " has delegates but no ComponentBehavior: Bound")
    ok(!/"sh"|"bash"|-c"/.test(src), f + " shells out")
}
const host = readFileSync(join(deskDir, "DeskWidgets.qml"), "utf8")
ok(/required property var modelData/.test(host), "DeskWidgets does not take Variants' modelData")
ok(/mask: Region \{\}/.test(host), "DeskWidgets is not click-through (mask: Region {})")
ok(/WlrLayer\.(Bottom|Background)/.test(host), "DeskWidgets is not on the Bottom / Background layer")
ok(/deskWidgets/.test(host) && /cfg\.x/.test(host) && /cfg\.y/.test(host), "DeskWidgets is not placed by layout.deskWidgets.x / .y")
const content = readFileSync(join(deskDir, "DeskWidgetsContent.qml"), "utf8")
ok(/Theme\.fontDisplay/.test(content), "the clock does not use Theme.fontDisplay")
ok(/SystemStats\.users/.test(content) && /onDestruction/.test(content), "SystemStats is not refcounted / released")
const pen = readFileSync(join(root, "modules/PenSurfaces.qml"), "utf8")
ok(/import qs\.modules\.desk/.test(pen) && /\bDeskWidgets \{\}/.test(pen), "PenSurfaces does not host DeskWidgets")
ok(/deskWidgets \|\| \{\}\)\.enabled === true && ShellState\.layout\.deskHud !== true/.test(pen), "DeskWidgets is not gated on deskWidgets.enabled && !deskHud")
ok(/deskWidgets:\s*\{\s*enabled:\s*false/.test(readFileSync(join(root, "services/state/LayoutState.qml"), "utf8")), "LayoutState has no deskWidgets default (off)")
console.log(failed ? "FAIL pen-desk static" : "PASS pen-desk static")

// ---- offscreen smoke ----
const shot = process.env.PEN_DESK_SHOT || ""
const dir = mkdtempSync(join(tmpdir(), "pen-desk-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const dd of [shellDir, runtimeDir, stateDir]) mkdirSync(dd, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.desk

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    FloatingWindow {
        implicitWidth: 640; implicitHeight: 400; visible: true
        Item {
            id: stage
            anchors.fill: parent
            Rectangle { anchors.fill: parent; color: Theme.base }
            DeskWidgetsContent { id: desk; x: 32; y: 32 }
        }
        Timer {
            interval: 2600; running: true
            onTriggered: {
                if (desk.implicitWidth < 250 || desk.implicitHeight < 150) { root.fail("desk too small " + desk.implicitWidth + "x" + desk.implicitHeight); return }
                if (SystemStats.users < 1 || !desk.held) { root.fail("SystemStats not held while visible"); return }
                if (Math.abs(desk.now.getTime() - Date.now()) > 2000) { root.fail("clock not ticking: " + desk.now); return }
                if (desk.cpuHist.length < 1) { root.fail("no CPU samples"); return }
                if (desk.sparkPts.length < 2) { root.fail("sparkline has no points"); return }
                if (!(desk.secFrac >= 0 && desk.secFrac <= 1)) { root.fail("seconds fraction " + desk.secFrac); return }
                if ("${shot}") stage.grabToImage(r => { r.saveToFile("${shot}"); hide.start() })
                else hide.start()
            }
        }
        Timer {
            id: hide; interval: 100
            onTriggered: { desk.visible = false; check.start() }
        }
        Timer {
            id: check; interval: 300
            onTriggered: {
                if (desk.held || SystemStats.users !== 0) { root.fail("SystemStats still held while hidden: " + SystemStats.users); return }
                if (desk.cpuHist.length !== 0) { root.fail("history kept while hidden"); return }
                desk.destroy()
                done.start()
            }
        }
        Timer {
            id: done; interval: 300
            onTriggered: {
                if (SystemStats.users !== 0) { root.fail("SystemStats leaked after destroy: " + SystemStats.users); return }
                console.log("CHECK_OK pen-desk"); Qt.quit()
            }
        }
    }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 30000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /CHECK_FAIL|WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|ERROR|WARN scene:|qml:.*Error/i.test(l))
    if (!out.includes("CHECK_OK pen-desk") || bad.length) { failed++; console.log("FAIL pen-desk smoke\n" + (bad.join("\n") || out.slice(-3000))) }
    else console.log("PASS pen-desk smoke")
    if (process.env.PEN_DESK_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK|qml/.test(l)).join("\n"))
} finally { rmSync(dir, { recursive: true, force: true }) }
process.exit(failed ? 1 : 0)
