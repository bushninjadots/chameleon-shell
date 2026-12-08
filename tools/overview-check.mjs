#!/usr/bin/env node
// overview-check — offscreen smoke test for the workspace overview port (modules/overview/): OverviewContent and
// WorkspacePeek mount clean in a FloatingWindow with fake Hyprland clients, open, select, carry, drag a window from the
// stage onto another thumbnail (moveWindow fires with the right address and workspace), close. Also checks the pure
// OverviewMath.js layout through vm.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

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
    const s = ctx.slots([{ id: 1 }, { id: 2 }, { id: 5, name: "music" }])
    if (s.length !== 4 || s[3].id !== 6 || !s[3].fresh) fail("math: fresh slot " + JSON.stringify(s))
    if (ctx.wsName(s[2], clients) !== "music" || ctx.wsName(s[1], clients) !== "firefox" || ctx.wsName(s[3], []) !== "new") fail("math: names")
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
    property int went: -1
    property bool closed: false
    FloatingWindow {
        implicitWidth: 1280; implicitHeight: 800; visible: true
        OverviewContent {
            id: ov
            anchors.fill: parent
            workspaces: [{ id: 1, name: "1" }, { id: 2, name: "2" }, { id: 4, name: "notes" }]
            activeId: 2
            focusedAddress: "0xb"
            screenRect: ({ x: 0, y: 0, w: 1920, h: 1080 })
            reserved: [0, 40, 0, 0]
            clients: [
                { address: "0xa", class: "kitty", title: "term", workspace: { id: 2 }, at: [10, 50], size: [940, 1020], focusHistoryID: 1 },
                { address: "0xb", class: "firefox", title: "web", workspace: { id: 2 }, at: [960, 50], size: [950, 1020], focusHistoryID: 0 },
                { address: "0xc", class: "mpv", title: "video", workspace: { id: 1 }, at: [300, 200], size: [800, 450], floating: true, focusHistoryID: 2 },
                { address: "0xd", class: "code", title: "hidden", workspace: { id: 4 }, at: [0, 40], size: [1920, 1040], hidden: true, focusHistoryID: 3 }
            ]
            onMoveWindow: (a, w) => root.moved.push(a + ">" + w)
            onGoWorkspace: id => root.went = id
            onCloseRequested: root.closed = true
        }
        WorkspacePeek {
            id: peek
            clients: ov.clients
            wsId: 2
            targetX: 40; targetY: 40
            shown: true
        }
    }
    Timer {
        interval: 300; running: true
        onTriggered: {
            const p = "${process.env.OVERVIEW_PRESET || ""}"
            if (p) ShellState.applyPreset(p)
            ov.open = true; step2.start()
        }
    }
    Timer {
        id: step2; interval: 700
        onTriggered: {
            if (ov.selected !== 1) { root.fail("open selects active ws, got " + ov.selected); return }
            if (ov.slotList.length !== 4) { root.fail("slots " + ov.slotList.length); return }
            if (ov.clock !== ov.clockEnd) { root.fail("open clock " + ov.clock + "/" + ov.clockEnd); return }
            ov.select(ov.selected + 1)
            if (ov.selected !== 2) { root.fail("select +1"); return }
            ov.select(-1)
            if (ov.selected !== 3) { root.fail("wrap"); return }
            ov.select(1, true)
            ov.carry(1)
            if (root.moved[0] !== "0xb>4" || ov.selected !== 2) { root.fail("carry " + JSON.stringify(root.moved)); return }
            ov.select(1, true)
            const shot = "${process.env.OVERVIEW_SHOT || ""}"
            if (shot) ov.grabToImage(r => r.saveToFile(shot))
            step3.start()
        }
    }
    Timer {
        id: step3; interval: 500
        onTriggered: {
            // grab the first window on the stage, carry it onto thumbnail 0 (workspace 1)
            const stage = ov.children.find(c => c.dropHover !== undefined) || null
            const t0 = ov.thumbAt(-1, -1)
            const rect = { addr: "0xa", title: "term", cls: "kitty", x: 0, y: 0, w: 100, h: 60, z: 0, hidden: false, floating: false, tr: 6, bl: 2 }
            ov.grab(rect, ov, 200, 200)
            ov.dragTo(260, 260)
            if (ov.dragAddr !== "0xa") { root.fail("drag did not lift"); return }
            let thumb = null
            for (let y = 0; y < ov.height && !thumb; y += 10) for (let x = 0; x < ov.width && !thumb; x += 10) {
                const t = ov.thumbAt(x, y); if (t && t.wsId === 1) thumb = { x: x + 5, y: y + 5 }
            }
            if (!thumb) { root.fail("no thumb for ws 1 found"); return }
            ov.dragTo(thumb.x, thumb.y)
            if (ov.dropWs !== 1) { root.fail("dropWs " + ov.dropWs); return }
            ov.release()
            if (root.moved[1] !== "0xa>1") { root.fail("drop move " + JSON.stringify(root.moved)); return }
            if (ov.dragAddr !== "" || ov.dropWs !== -1) { root.fail("drag state not cleared"); return }
            ov.go(4)
            if (root.went !== 4) { root.fail("go"); return }
            ov.open = false
            step4.start()
        }
    }
    Timer {
        id: step4; interval: 900
        onTriggered: {
            if (ov.clock !== 0) { root.fail("close clock " + ov.clock); return }
            if (peek.height <= 0) { root.fail("peek height"); return }
            console.log("CHECK_OK overview")
            Qt.quit()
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
    const bad = out.split("\n").filter(l => !/(hyprland socket|Cannot connect to hyprland|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /(WARN|ERROR).*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|qrc:|file:)|ERROR|WARN scene:|WARN qml:/i.test(l))
    const pass = out.includes("CHECK_OK overview") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL overview smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-30) }, null, 1)) }
    else console.log("PASS overview smoke")
    if (process.env.OVERVIEW_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
