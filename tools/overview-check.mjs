#!/usr/bin/env node
// overview-check — the shared workspace-overview pieces (modules/overview/): OverviewMath.js through vm, then offscreen:
// WorkspaceMini keeps one MiniWindow per window across client-list publishes (a title change must not rebuild them),
// a press on a window that disappears cancels it, GridOverview keeps a drag alive across a publish and cancels it when
// the carried window vanishes, Tab is left to the host, the selected card is announced, and WorkspacePeek mounts.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { isNoDesktopWarning } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const fail = (m) => { failed++; console.log("FAIL " + m) }

// ---- pure math ----
{
    const src = readFileSync(join(root, "modules/overview/OverviewMath.js"), "utf8").replace(/^\.pragma library/m, "")
    const ctx = {}
    vm.createContext(ctx)
    vm.runInContext(src, ctx)
    const scr = { x: 1920, y: 0, w: 1920, h: 1080 }
    const clients = [
        { address: "0xa", class: "kitty", title: "term", workspace: { id: 2 }, at: [1930, 40], size: [960, 1030], focusHistoryID: 1 },
        { address: "0xb", class: "firefox", title: "web", workspace: { id: 2 }, at: [2890, 40], size: [940, 1030], focusHistoryID: 0 },
        { address: "0xc", class: "mpv", title: "vid", workspace: { id: 3 }, at: [0, 0], size: [10, 10], fullscreen: 2, focusHistoryID: 2 }
    ]
    const r = ctx.miniRects(clients, 2, scr, 192)
    if (r.length !== 2 || r[1].addr !== "0xb") fail("math: windowsOn order " + JSON.stringify(r.map(x => x.addr)))
    if (Math.abs(r[0].x - 1) > 1e-6 || Math.abs(r[0].w - 96) > 1e-6) fail("math: scale " + JSON.stringify(r[0]))
    const f = ctx.miniRects(clients, 3, scr, 192)[0]
    if (f.x !== 0 || f.w !== 192) fail("math: fullscreen fills " + JSON.stringify(f))
    const over = ctx.miniRects([Object.assign({}, clients[0], { floating: true }), clients[1]], 2, scr, 192)
    if (over[1].addr !== "0xa" || over[1].z !== 1) fail("math: a floating window stays above the tiles " + JSON.stringify(over))
    if (ctx.rectKey(r[0], 0) !== "0xa" || ctx.rectKey({ addr: "" }, 3) !== "#3") fail("math: rectKey")
    const ents = ctx.wsEntries([{ id: 1, name: "1", monitor: { id: 0 } }, { id: -98, name: "special" }, { id: 5, name: "music", monitor: 1 }])
    if (ents.length !== 2 || ents[0].mon !== 0 || ents[1].mon !== 1) fail("math: wsEntries " + JSON.stringify(ents))
    const sl = ctx.monitorSlots(ents, 1, 5, 3)
    if (JSON.stringify(sl.map(w => w.id)) !== "[2,3,5]" || sl[2].name !== "music") fail("math: monitorSlots " + JSON.stringify(sl))
    if (ctx.monitorSlots(ents, -1, 1, 2).length !== 2) fail("math: monitorSlots all monitors")
    if (ctx.wsName({ id: 5, name: "music" }, clients) !== "music" || ctx.wsName({ id: 2, name: "2" }, clients) !== "firefox"
        || ctx.wsName({ id: 9, name: "" }, []) !== "empty") fail("math: names")
    if (ctx.wrap(-1, 4) !== 3 || ctx.phase(0, 0, 220) !== 0 || ctx.phase(220, 0, 220) !== 1) fail("math: wrap/phase")
    if (ctx.miniHeight(scr, 192) !== 108) fail("math: miniHeight")
    if (!failed) console.log("PASS overview math")
}

// ---- offscreen mount ----
const dir = mkdtempSync(join(tmpdir(), "overview-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.overview

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    property var moved: []
    property int cancels: 0
    property int gridCancels: 0
    function win(addr, ws, title, x) {
        return { address: addr, class: "kitty", title: title, workspace: { id: ws }, at: [x, 50], size: [900, 1000], focusHistoryID: x }
    }
    function wins(item) { return item.children.filter(c => c.rect !== undefined && c.toplevel !== undefined) }
    function winFor(item, addr) { return root.wins(item).find(c => c.rect.addr === addr) || null }
    FloatingWindow {
        implicitWidth: 1400; implicitHeight: 700; visible: true
        WorkspaceMini {
            id: mini
            width: 384
            wsId: 2
            interactive: true
            clients: [root.win("0xa", 2, "term", 10), root.win("0xb", 2, "web", 960), root.win("0xc", 1, "other", 10)]
            onCancelled: root.cancels++
        }
        GridOverview {
            id: ov
            y: 260
            width: parent.width
            height: ov.implicitHeight
            open: true
            live: false
            workspaces: [{ id: 1, name: "1" }, { id: 2, name: "2" }, { id: 3, name: "3" }]
            activeId: 1
            clients: [root.win("0xa", 1, "term", 10), root.win("0xb", 1, "web", 960)]
            onMoveWindow: (a, w) => root.moved.push(a + ">" + w)
        }
        WorkspacePeek { id: peek; clients: ov.clients; wsId: 1; targetX: 40; targetY: 40; shown: true }
    }
    Timer {
        interval: 600; running: true
        onTriggered: {
            if (root.wins(mini).length !== 2) { root.fail("mini windows " + root.wins(mini).length); return }
            const a0 = root.winFor(mini, "0xa")
            mini.clients = [root.win("0xa", 2, "term — renamed", 10), root.win("0xb", 2, "web", 960), root.win("0xc", 1, "other", 10)]
            const a1 = root.winFor(mini, "0xa")
            if (a1 !== a0) { root.fail("a title change rebuilt the window delegate"); return }
            if (a1.rect.title !== "term — renamed") { root.fail("rect not updated in place: " + a1.rect.title); return }
            a1.grabbed(a1.rect, a1, 5, 5)
            if (mini.heldAddr !== "0xa") { root.fail("held address " + mini.heldAddr); return }
            mini.clients = [root.win("0xb", 2, "web", 960)]
            if (root.cancels !== 1 || mini.heldAddr !== "") { root.fail("a vanished pressed window must cancel: " + root.cancels); return }
            if (root.winFor(mini, "0xb") === null || root.wins(mini).length !== 1) { root.fail("window removal"); return }

            // grid: a drag survives a publish and is cancelled when the carried window disappears
            const c0 = ov.cardItem(0), c1 = ov.cardItem(1)
            const start = c0.mapToItem(ov, 40, 40), target = c1.mapToItem(ov, c1.width / 2, c1.height / 2)
            const rect = { addr: "0xa", title: "term", cls: "kitty", x: 0, y: 0, w: 100, h: 60, z: 0, hidden: false, floating: false, tr: 6, bl: 2 }
            ov.grab(c0, rect, c0, start.x, start.y)
            ov.dragTo(start.x + 30, start.y + 30)
            if (!ov.dragActive) { root.fail("grid drag did not lift"); return }
            ov.clients = [root.win("0xa", 1, "term 2", 10), root.win("0xb", 1, "web", 960)]
            if (!ov.dragActive || ov.dragAddr !== "0xa") { root.fail("a publish dropped the drag"); return }
            ov.dragTo(target.x, target.y)
            if (ov.dropWs !== 2) { root.fail("dropWs " + ov.dropWs); return }
            ov.clients = [root.win("0xb", 1, "web", 960)]
            if (ov.dragActive || ov.drag !== null || ov.dropWs !== -1) { root.fail("a vanished carried window must cancel the drag"); return }
            ov.release()
            if (root.moved.length !== 0) { root.fail("cancelled drag still moved " + JSON.stringify(root.moved)); return }

            if (ov.handleKey({ key: Qt.Key_Tab, modifiers: 0 })) { root.fail("Tab must be left to the host"); return }
            ov.moveCard(1)
            if (ov.Accessible.name.indexOf("workspace 2 selected") < 0) { root.fail("selected card not announced: " + ov.Accessible.name); return }
            if (peek.height <= 0) { root.fail("peek height"); return }
            const shot = "${process.env.OVERVIEW_SHOT || ""}"
            if (shot) ov.grabToImage(r => { r.saveToFile(shot); console.log("CHECK_OK overview"); Qt.quit() })
            else { console.log("CHECK_OK overview"); Qt.quit() }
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
    const bad = out.split("\n").filter(l => !isNoDesktopWarning(l) && !/(hyprland socket|Cannot connect to hyprland|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /(WARN|ERROR).*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|qrc:|file:)|ERROR|WARN scene:|WARN qml:/i.test(l))
    const pass = out.includes("CHECK_OK overview") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL overview smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-30) }, null, 1)) }
    else console.log("PASS overview smoke")
    if (process.env.OVERVIEW_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)