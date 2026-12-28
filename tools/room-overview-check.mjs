#!/usr/bin/env node
// room-overview-check — the dark room (modules/overview/room/): where things hang (RoomMath), then the whole room offscreen:
// it opens on the real windows, settles, rests, answers keys, mouse and search, turns around halfway, and leaves nothing behind.
import assert from "node:assert/strict"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { hasProgram, isNoDesktopWarning, skip } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = p => readFileSync(join(root, p), "utf8")
let pass = 0
const ok = (name, good, more) => { assert.ok(good, name + (more === undefined ? "" : ": " + JSON.stringify(more, null, 1))); console.log("ok   " + name); pass++ }

// ── the places ──
const RM = {}
vm.runInNewContext(read("modules/overview/room/RoomMath.js").replace(/^\.pragma library/m, ""), RM)
const near = (a, b, e = 0.01) => Math.abs(a - b) < e
for (const [W, H] of [[1920, 1080], [2560, 1440], [1280, 1024], [3440, 1440]]) {
    const flat = RM.between([0, 195, 1500 * W / 1920, 0], 1, W, H), p = RM.project(flat, -W / 2, -H / 2, W, H)
    ok(`${W}x${H}: from the desktop the front workspace lies exactly on the real one`, near(p.x, 0) && near(p.y, 0) && near(p.d, 1), p)
    let missed = []
    for (let count = 1; count <= 13; count++) for (let front = 0; front < count; front++) {
        const all = RM.places(count, front, W, H)
        if (all.length !== count || all[front].back || all[front].yaw !== 0) missed.push([count, front, "front"])
        const mids = all.map(q => RM.project([q.x, q.y, q.z, q.yaw], 0, 0, W, H))
        mids.forEach((m, i) => { if (!(m.x > 0 && m.x < W && m.y > 0 && m.y < H)) missed.push([count, front, i]) })
        const back = all.map((q, i) => i).filter(i => all[i].back)
        for (let k = 1; k < back.length; k++) if (near(mids[back[k]].y, mids[back[k - 1]].y, 1) && mids[back[k]].x - mids[back[k - 1]].x < W / mids[back[k]].d) missed.push([count, front, "overlap"])
    }
    ok(`${W}x${H}: 1 to 13 workspaces, every middle on the screen and no two in a row overlap`, missed.length === 0, missed.slice(0, 5))
}
const pose = [1500, 180, 2480, 0.95], there = RM.project(pose, 300, -120, 1920, 1080), back = RM.touch(pose, there.x, there.y, 1920, 1080)
ok("a point found under the pointer is the one drawn there", near(back.x, 300, 0.1) && near(back.y, -120, 0.1), back)
const client = (address, ws, x, y, w, h, more) => Object.assign({ address, class: "a", title: "A", workspace: { id: ws }, at: [x, y], size: [w, h], mapped: true, focusHistoryID: 1 }, more)
const second = RM.windows([client("0x1", 1, 1920, 0, 960, 1080), client("0x2", 1, 3840, 0, 960, 1080), client("0x3", 2, 0, 0, 10, 10, { fullscreen: 2 }), client("0x4", 2, 0, 0, 99, 99, { hidden: true }), client("0x5", -99, 0, 0, 99, 99)], { x: 1920, y: 0, w: 1920, h: 1080 })
ok("windows are placed from their own screen's middle", second["0x1"].x === -480 && second["0x1"].y === 0)
ok("windows past the screen's edge shrink their workspace to one screen", near(second["0x2"].fit, 0.5) && second["0x1"].fit === second["0x2"].fit)
ok("a full-screen window fills its workspace; hidden and special ones stay out", second["0x3"].w === 1920 && Object.keys(second).length === 3)
ok("found letters", JSON.stringify(RM.found("Low Orbit - Comet", " COM ")) === "[12,3]" && RM.found("abc", "x") === null && RM.found("abc", " ") === null)

// ── the rules ──
const V = {}, files = ["RoomActions", "RoomBackdrop", "RoomFoot", "RoomKeys", "RoomMotion", "RoomOverview", "RoomPicture", "RoomPlace", "RoomSearch", "RoomWindow"]
vm.runInNewContext(read("services/state/StateValidator.js").replace(/^\.pragma library/m, "").replace(/^\.import.*$/mg, ""), V)
ok("the room is the default and the cards stay a choice", /overviewLook: "room"/.test(read("services/state/LayoutState.qml")) && JSON.stringify(V.enums.overviewLook) === '["room","canvas"]' && /overviewLook/.test(read("modules/customizer/InkBackdropCard.qml")))
ok("no canvas the size of the screen, no timer that repeats", files.every(f => !/\bCanvas \{|repeat: true/.test(read(`modules/overview/room/${f}.qml`))))
ok("the clock runs only while something moves", /FrameAnimation \{[^}]*running: motion\.awake && motion\.ov\.running/.test(read("modules/overview/room/RoomMotion.qml")))
ok("ink off and less motion take the dust away", /dustSteps: !ink \? 0/.test(read("modules/overview/room/RoomOverview.qml")) && /ink: !InkLevel\.plain/.test(read("modules/overview/room/RoomOverview.qml")))

// ── the room itself ──
if (!hasProgram("quickshell")) skip("quickshell is not installed (the places were checked)")
const dir = mkdtempSync(join(tmpdir(), "room-check-"))
try {
    const shell = join(dir, "shell"), rt = join(dir, "rt"), st = join(dir, "st")
    for (const d of [shell, st]) mkdirSync(d)
    mkdirSync(rt, { mode: 0o700 })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shell, sub))
    writeFileSync(join(shell, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.overview.room

ShellRoot {
    id: root
    property var said: []
    property int at: 0
    property real since: 0
    property int restRev: 0
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.exit(1) }
    function key(k, mod) { return ov.handleKey({ key: k, modifiers: mod || 0, text: "", isAutoRepeat: false }) }
    function middle(addr) { const p = ov.motion.poses[addr], d = 1 + (p[2] + p[6]) / (1500 * ov.width / 1920); return Qt.point(ov.width / 2 + (p[0] + p[4]) / d, ov.height / 2 + (p[1] + p[5]) / d) }
    function moved(addr, ws) { ov.clients = ov.clients.map(c => c.address === addr ? Object.assign({}, c, { workspace: { id: ws } }) : c) }
    function told(s) { const at = said.indexOf(s); return at >= 0 }
    readonly property bool calm: ov.phase === "room" && !ov.motion.awake
    // [name, what to do, what must come true]
    readonly property var steps: [
        ["opens where the windows are", () => { ov.open = true }, () => ov.phase === "room"],
        ["settles and rests", () => {}, () => root.calm && ov.motion.n === 0 && ov.motion.veil === 1 && ov.frontId === 1],
        ["draws nothing while it rests", () => { root.restRev = ov.motion.rev }, () => Date.now() - root.since > 600 && ov.motion.rev === root.restRev],
        ["Right turns", () => root.key(Qt.Key_Right), () => ov.frontId === 2 && root.calm],
        ["Shift+Tab goes back", () => root.key(Qt.Key_Backtab, Qt.ShiftModifier), () => ov.frontId === 1 && root.calm],
        ["End faces the new workspace", () => root.key(Qt.Key_End), () => ov.frontId === ov.newId],
        ["Home faces the first one, turned around halfway", () => root.key(Qt.Key_Home), () => ov.frontId === 1 && root.calm],
        ["Down picks a window", () => root.key(Qt.Key_Down), () => ov.pickAddr === "0x1a"],
        ["Shift+Right takes it along", () => root.key(Qt.Key_Right, Qt.ShiftModifier), () => root.told("move 0x1a 2 split") && ov.frontId === 2],
        ["Hyprland moves it and the pick stays", () => root.moved("0x1a", 2), () => ov.pickAddr === "0x1a" && root.calm],
        ["Delete closes the picked window once", () => root.key(Qt.Key_Delete), () => root.told("close 0x1a")],
        ["it goes, the rest stays", () => { ov.clients = ov.clients.filter(c => c.address !== "0x1a") }, () => !ov.motion.poses["0x1a"] && root.calm],
        ["a search finds a window by its title", () => { ov.query = "comet" }, () => ov.foundAddr === "0x3a" && ov.foundWs === 3 && root.calm],
        ["Escape empties the search, the room stays", () => root.key(Qt.Key_Escape), () => ov.query === "" && ov.open && root.calm],
        ["a search for nothing is no trouble", () => { ov.query = "zzzz" }, () => ov.match === null && root.key(Qt.Key_Return)],
        ["back to the first one", () => { ov.query = ""; root.key(Qt.Key_Home) }, () => ov.frontId === 1 && root.calm],
        ["the pointer finds the window under it", () => { const p = root.middle("0x1b"); ov.actions.move(p.x, p.y, 0) }, () => ov.hoverAddr === "0x1b" && root.calm],
        ["picked up", () => { const p = root.middle("0x1b"); ov.actions.press(p.x, p.y, Qt.LeftButton); ov.actions.move(p.x + 20, p.y, 0) }, () => ov.heldAddr === "0x1b" && ov.dropWs === -1],
        ["carried to another workspace", () => { const p = ov.motion.planes[2], d = 1 + p[2] / (1500 * ov.width / 1920); ov.actions.move(Math.min(ov.width - 20, ov.width / 2 + p[0] / d), ov.height / 2 + p[1] / d, 0) }, () => ov.dropWs === 2],
        ["let go there", () => ov.actions.release(ov.pointer.x, ov.pointer.y, Qt.LeftButton), () => root.told("move 0x1b 2 split")],
        ["it stays in your hand until Hyprland has moved it", () => root.moved("0x1b", 2), () => ov.drag === null && ov.wins["0x1b"].ws === 2 && root.calm],
        ["an agent that waits steps forward", () => { ov.asks = { addr: "0x1b", app: "Agent", text: "Shall I?" } }, () => ov.motion.poses["0x1b"][6] < -200 * ov.width / 1920 && root.calm],
        ["Enter walks in", () => { ov.asks = null; root.key(Qt.Key_Right); root.key(Qt.Key_Return) }, () => root.told("go 2") && ov.phase === "closing"],
        ["opened again halfway, it turns around where it is", () => { const n = ov.motion.n; ov.open = true; if (Math.abs(n - ov.motion.n) > 0.001) root.fail("jumped") }, () => root.calm && ov.motion.n === 0],
        ["closes to nothing", () => { ov.open = false }, () => ov.phase === "idle" && !ov.motion.awake && !ov.shown && ov.clock === 0 && Object.keys(ov.motion.poses).length === 0],
        ["with less motion it is there at once", () => { ShellState.set("theme", "reducedMotion", true); ov.open = true }, () => root.calm && ov.motion.n === 0 && ov.dustSteps === 0],
        ["and gone at once", () => { ov.open = false }, () => ov.phase === "idle"],
        ["an empty desktop opens too", () => { ShellState.set("theme", "reducedMotion", false); ov.clients = []; ov.open = true }, () => root.calm],
        ["and closes", () => root.key(Qt.Key_Escape), () => ov.phase === "idle"]
    ]
    FloatingWindow {
        implicitWidth: 1600; implicitHeight: 900; visible: true
        RoomOverview {
            id: ov
            anchors.fill: parent
            activeId: 1
            onCloseRequested: open = false
            onGoWorkspace: id => { root.said.push("go " + id); open = false }
            onMoveWindow: (addr, ws, mode) => root.said.push("move " + addr + " " + ws + " " + mode)
            onCloseWindowRequested: addr => root.said.push("close " + addr)
            focusedAddress: "0x1a"
            takenIds: [1, 2, 3, 4]
            workspaces: [{ id: 1, name: "code" }, { id: 2, name: "studio" }, { id: 3, name: "music" }, { id: 4, name: "4" }]
            clients: [
                { address: "0x1a", class: "kitty", title: "nvim", workspace: { id: 1 }, at: [24, 56], size: [920, 980], mapped: true, focusHistoryID: 0 },
                { address: "0x1b", class: "zen", title: "Hyprland", workspace: { id: 1 }, at: [968, 56], size: [928, 980], mapped: true, focusHistoryID: 1 },
                { address: "0x2a", class: "blender", title: "Workshop.blend", workspace: { id: 2 }, at: [24, 56], size: [1872, 980], mapped: true, focusHistoryID: 2 },
                { address: "0x3a", class: "mpv", title: "Low Orbit - Comet", workspace: { id: 3 }, at: [24, 56], size: [1872, 980], mapped: true, focusHistoryID: 3 }
            ]
        }
    }
    Timer {
        interval: 16; repeat: true; running: true
        property bool begun: false
        onTriggered: {
            const s = root.steps[root.at]
            if (!begun) { begun = true; root.since = Date.now(); s[1](); return }
            if (s[2]()) {
                console.log("STEP " + s[0]); root.at++; begun = false
                if (root.at === root.steps.length) { console.log("CHECK_OK room"); Qt.exit(0) }
            } else if (Date.now() - root.since > 9000) root.fail(s[0] + " " + JSON.stringify({ phase: ov.phase, n: ov.motion.n, veil: ov.motion.veil, awake: ov.motion.awake, front: ov.frontId, pick: ov.pickAddr, hover: ov.hoverAddr, drop: ov.dropWs, match: ov.match, said: root.said }))
        }
    }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: rt, XDG_STATE_HOME: st, HOME: dir })
    for (const k of ["WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS", "HYPRLAND_INSTANCE_SIGNATURE"]) delete env[k]
    const res = spawnSync("quickshell", ["-p", shell], { env, encoding: "utf8", timeout: 100000 })
    const lines = ((res.stdout || "") + "\n" + (res.stderr || "")).split("\n")
    for (const l of lines) { const m = l.match(/STEP (.*?)(\x1b|$)/); if (m) ok(m[1], true) }
    const bad = lines.filter(l => !isNoDesktopWarning(l) && /(WARN|ERROR).*(TypeError|ReferenceError|Cannot|Unable|Required property|is not a type|Binding loop|undefined)|WARN scene:/i.test(l))
    ok("every step came true, with no warnings", res.status === 0 && lines.some(l => l.includes("CHECK_OK room")) && !bad.length, { status: res.status, bad, tail: lines.slice(-12) })
} finally {
    rmSync(dir, { recursive: true, force: true })
}
console.log(`room-overview-check: ${pass}/${pass} checks passed`)
