#!/usr/bin/env node
// pen-mounts-check — the pen.dev inspector (modules/customizer/pen) only works if every surface it switches on is
// hosted. Static part: shell.qml holds one LazyLoader per key (wallProcedural, barStyle cyber/relay/faultline,
// reactor.enabled), each hosted window takes Variants' modelData, and the reactor IPC exists. Smoke part: mounts
// DotMatrixText (the Relay dot-matrix clock) offscreen and fails on any QML warning / TypeError / ReferenceError / "is not a type".
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (cond, msg) => { if (!cond) { failed++; console.log("FAIL " + msg) } }

const shell = readFileSync(join(root, "modules/PenSurfaces.qml"), "utf8")
const shellQml = readFileSync(join(root, "shell.qml"), "utf8")
ok(/\bPenSurfaces \{/.test(readFileSync(join(root, "shell.qml"), "utf8")), "shell.qml does not host PenSurfaces")
const hosts = [
    ["ProceduralWallpaper", /ShellState\.layout\.wallProcedural/, "modules/wallpaper/ProceduralWallpaper.qml"],
    ["CyberBar", /barStyle === "cyber"/, "modules/cyber/CyberBar.qml"],
    ["RelayBar", /barStyle === "relay"/, "modules/relay/RelayBar.qml"],
    ["CornerReactor", /reactor \|\| \{\}\)\.enabled === true/, "modules/reactor/CornerReactor.qml"],
    ["DaybreakBar", /barStyle === "daybreak" \|\| ShellState\.layout\.barStyle === "faultline"/, "modules/daybreak/DaybreakBar.qml"],
    ["DaybreakInbox", /active: root\.dayInbox/, "modules/daybreak/DaybreakInbox.qml"],
]
// single-window surfaces (no Variants): hosted and gated
ok(/^\s*WorkspaceOverview \{\}/m.test(shell), "PenSurfaces does not host WorkspaceOverview")
for (const gone of ["CrtOverlay", "RelayDesk {", "DeskWidgets", "WorkspaceIndex"]) ok(!shell.includes(gone), "PenSurfaces still hosts removed " + gone)
ok(/\bControlHub \{\}/.test(shell) && /function hub\(\)/.test(shellQml), "ControlHub not hosted or hub IPC missing")
for (const [type, gate, file] of hosts) {
    ok(new RegExp("\\b" + type + " \\{\\}").test(shell), "shell.qml does not host " + type)
    ok(gate.test(shell), "shell.qml has no gate for " + type)
    ok(/required property var modelData/.test(readFileSync(join(root, file), "utf8")), file + " does not take modelData")
}
ok(/function reactor\(\)/.test(shellQml), "shell.qml has no reactor IPC")
console.log(failed ? "FAIL pen-mounts static" : "PASS pen-mounts static")

const dir = mkdtempSync(join(tmpdir(), "pen-mounts-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const dd of [shellDir, runtimeDir, stateDir]) mkdirSync(dd, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.components

ShellRoot {
    id: root
    FloatingWindow {
        implicitWidth: 400; implicitHeight: 640; visible: true
        Item {
            id: stage
            anchors.fill: parent
            Rectangle { anchors.fill: parent; color: Theme.base }
            DotMatrixText { id: desk; x: 20; y: 20; text: "12:34"; dot: 4 }
        }
        Timer {
            interval: 1500; running: true
            onTriggered: {
                if (desk.implicitHeight < 20 || desk.implicitWidth < 60) { console.log("CHECK_FAIL dot-matrix clock size " + desk.implicitWidth + "x" + desk.implicitHeight); Qt.quit(); return }
                if ("${process.env.PEN_MOUNTS_SHOT || ""}") stage.grabToImage(r => r.saveToFile("${process.env.PEN_MOUNTS_SHOT || ""}"))
                done.start()
            }
        }
        Timer { id: done; interval: 400; onTriggered: { console.log("CHECK_OK pen-mounts"); Qt.quit() } }
    }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 25000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /CHECK_FAIL|WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|ERROR|WARN scene:|qml:.*Error/i.test(l))
    if (!out.includes("CHECK_OK pen-mounts") || bad.length) { failed++; console.log("FAIL pen-mounts smoke\n" + (bad.join("\n") || out.slice(-3000))) }
    else console.log("PASS pen-mounts smoke")
} finally { rmSync(dir, { recursive: true, force: true }) }
process.exit(failed ? 1 : 0)
