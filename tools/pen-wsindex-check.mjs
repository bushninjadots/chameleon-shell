#!/usr/bin/env node
// pen-wsindex-check — the typographic workspace index (modules/overview/WorkspaceIndex*, layout.switcherStyle = "index"):
// pure rules in WsIndexMath.js through vm, then an offscreen smoke test that mounts WorkspaceIndexContent in a
// FloatingWindow with fake workspaces / clients, opens it, moves the selection, carries the focused window, drags a
// window chip onto another row, goes, closes, and fails on any QML warning / TypeError / ReferenceError / "is not a type".
// PEN_WSINDEX_SHOT=/path.png saves a screenshot of the open index (mid-drag with PEN_WSINDEX_DRAGSHOT=/path2.png).
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (cond, msg) => { if (!cond) { failed++; console.log("FAIL " + msg) } }

// ---- pure rules ----
const src = readFileSync(join(root, "modules/overview/WsIndexMath.js"), "utf8").replace(/^\.pragma library\s*/, "")
const WM = { Math, String, Number, Object }
vm.createContext(WM); vm.runInContext(src, WM)
const J = v => JSON.stringify(v)
ok(J(WM.rowIds([])) === J([1, 2, 3, 4, 5, 6]), "rowIds default 1..6")
ok(J(WM.rowIds([2, 9])) === J([1, 2, 3, 4, 5, 6, 7, 8, 9]), "rowIds fills to highest " + J(WM.rowIds([2, 9])))
ok(J(WM.rowIds([1, 40, -98, 3])) === J([1, 2, 3, 4, 5, 6, 40]), "rowIds keeps far ids, drops special " + J(WM.rowIds([1, 40, -98, 3])))
ok(WM.nameOf(1) === "main" && WM.nameOf(6) === "float" && WM.nameOf(7) === "ws 7", "names")
ok(WM.pad2(3) === "03" && WM.pad2(12) === "12" && WM.wrap(-1, 6) === 5 && WM.wrap(6, 6) === 0, "pad2 / wrap")
const cl = [
    { address: "0xb", workspace: { id: 2 }, class: "kitty", title: "b", at: [900, 0] },
    { address: "0xa", workspace: { id: 2 }, class: "firefox", title: "a", at: [10, 0] },
    { address: "0xc", workspace: { id: -98 }, class: "x", title: "special", at: [0, 0] },
    { address: "0xd", workspace: { id: 3 }, class: "x", title: "unmapped", mapped: false }
]
const rs = WM.rows([1, 2, 3], cl, "0xb")
ok(rs.length === 3 && rs[0].wins.length === 0 && rs[2].wins.length === 0, "rows skip special + unmapped")
ok(J(rs[1].wins.map(w => w.addr)) === J(["0xa", "0xb"]) && rs[1].wins[1].focused && !rs[1].wins[0].focused, "rows sort + focus")
ok(WM.phase(0, 0, 220) === 0 && WM.phase(220, 0, 220) === 1 && WM.phase(50, 60, 220) === 0, "phase")
console.log(failed ? "FAIL pen-wsindex rules" : "PASS pen-wsindex rules")

// the host needs a layer-shell backend, so it is only checked statically: wired to the right state and helpers
const host = readFileSync(join(root, "modules/overview/WorkspaceIndex.qml"), "utf8")
ok(/Ui\.workspaceOverviewOpen && ShellState\.layout\.switcherStyle === "index"/.test(host), "host gate")
ok(/RelayHold \{ target: Hypr; key: "windowUsers"; when: win\.visible \}/.test(host), "host holds Hypr.windowUsers while visible")
ok(/Hypr\.moveWindowToWorkspace\(addr, ws, false\)/.test(host) && /Hypr\.focusWorkspace\(id\)/.test(host), "host dispatch helpers")
ok(!/sh -c|bash -c/.test(host), "no shell strings")

// ---- offscreen smoke ----
const shot = process.env.PEN_WSINDEX_SHOT || "", dragShot = process.env.PEN_WSINDEX_DRAGSHOT || ""
const dir = mkdtempSync(join(tmpdir(), "pen-wsindex-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const dd of [shellDir, runtimeDir, stateDir]) mkdirSync(dd, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.overview

ShellRoot {
    id: root
    property var moves: []
    property var gone: []
    property var focused: []
    property int closes: 0
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    FloatingWindow {
        implicitWidth: 1920; implicitHeight: 1080; visible: true
        Item {
            id: stage
            anchors.fill: parent
            Rectangle { anchors.fill: parent; color: Theme.elevated }
            Rectangle { x: 300; y: 140; width: 900; height: 600; color: Theme.surface; border.color: Theme.hairline }
            WorkspaceIndexContent {
                id: view
                anchors.fill: parent
                workspaceIds: [1, 2, 3, 5]
                activeId: 2
                focusedAddress: "0xb"
                clients: [
                    { address: "0xa", workspace: { id: 1 }, class: "firefox", title: "web", at: [0, 0] },
                    { address: "0xb", workspace: { id: 2 }, class: "kitty", title: "term", at: [0, 0] },
                    { address: "0xc", workspace: { id: 2 }, class: "code", title: "editor", at: [900, 0] },
                    { address: "0xe", workspace: { id: 2 }, class: "org.gnome.Nautilus", title: "files", at: [1300, 0], hidden: true },
                    { address: "0xd", workspace: { id: 3 }, class: "spotify", title: "music", at: [0, 0] }
                ]
                onMoveWindow: (a, w) => root.moves.push(a + ">" + w)
                onGoWorkspace: id => root.gone.push(id)
                onFocusWindow: a => root.focused.push(a)
                onCloseRequested: root.closes++
            }
        }
        Timer { interval: 400; running: true; onTriggered: { view.open = true; step1.start() } }
        Timer {
            id: step1; interval: 1200
            onTriggered: {
                if (view.ids.length !== 6) { root.fail("rows " + JSON.stringify(view.ids)); return }
                if (view.selected !== 1) { root.fail("open did not select the active row: " + view.selected); return }
                if (view.clock < view.clockEnd - 0.5) { root.fail("open clock stuck at " + view.clock); return }
                if (view.rowList[1].wins.length !== 3) { root.fail("row 2 windows " + JSON.stringify(view.rowList[1])); return }
                if ("${shot}") stage.grabToImage(r => r.saveToFile("${shot}"))
                step1b.start()
            }
        }
        Timer {
            id: step1b; interval: 300
            onTriggered: {
                view.select(view.selected + 1)
                step2.start()
            }
        }
        Timer {
            id: step2; interval: 900
            onTriggered: {
                if (view.selected !== 2) { root.fail("select +1 -> " + view.selected); return }
                view.select(-1)
                if (view.selected !== 5) { root.fail("select wraps -> " + view.selected); return }
                view.select(1)
                view.carry(1)
                if (root.moves[0] !== "0xb>3" || view.selected !== 2) { root.fail("carry " + JSON.stringify(root.moves) + " sel " + view.selected); return }
                // drag 0xc (row 2) onto row 4
                const chip = view.rowItem(1).chip(1)
                const p = chip.mapToItem(view, 4, 4)
                view.grab(chip.win, chip, p.x, p.y, 2)
                const r4 = view.rowItem(3)
                const q = r4.mapToItem(view, r4.width * 0.4, r4.height * 0.5)
                view.dragTo(p.x + 20, p.y + 20)
                view.dragTo(q.x, q.y)
                if (view.dragAddr !== "0xc" || view.dropWs !== 4) { root.fail("drag state " + view.dragAddr + " drop " + view.dropWs); return }
                step3.start()
            }
        }
        Timer {
            id: step3; interval: 700
            onTriggered: {
                if ("${dragShot}") stage.grabToImage(r => r.saveToFile("${dragShot}"))
                step3b.start()
            }
        }
        Timer {
            id: step3b; interval: 300
            onTriggered: {
                view.release()
                if (root.moves[1] !== "0xc>4" || view.selected !== 3 || view.dragAddr !== "") { root.fail("drop " + JSON.stringify(root.moves) + " sel " + view.selected); return }
                view.grab({ addr: "0xa", cls: "firefox" }, view, 10, 10, 1)
                view.release()
                if (root.focused[0] !== "0xa") { root.fail("click did not focus " + JSON.stringify(root.focused)); return }
                view.go(view.ids[view.selected])
                if (root.gone[0] !== 4) { root.fail("go " + JSON.stringify(root.gone)); return }
                view.open = false
                step4.start()
            }
        }
        Timer {
            id: step4; interval: 1200
            onTriggered: {
                if (view.clock > 0.01 || view.shown) { root.fail("close clock " + view.clock); return }
                console.log("CHECK_OK pen-wsindex")
                Qt.quit()
            }
        }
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
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|ERROR|WARN scene:|qml:.*Error/i.test(l))
    const pass = out.includes("CHECK_OK pen-wsindex") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL pen-wsindex smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-25) }, null, 1)) }
    else console.log("PASS pen-wsindex smoke")
    if (process.env.PEN_WSINDEX_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
