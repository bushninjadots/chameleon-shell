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
const near1 = RM.closePlace(1896, 1020, { x0: 12, y0: 34, x1: 1908, y1: 1068 }, 1920, 1080), near2 = RM.closePlace(400, 300, { x0: 0, y0: 0, x1: 1920, y1: 1080 }, 1920, 1080)
ok("a window looked at closely fits inside the frame, and a small one is never blown up", near1[2] > 0 && 1896 / (1 + near1[2] / 1500) <= 0.861 * 1896 && near2[2] === 0)
ok("found letters", JSON.stringify(RM.found("Low Orbit - Comet", " COM ")) === "[12,3]" && RM.found("abc", "x") === null && RM.found("abc", " ") === null)

// ── a window in your hand ── among the tiles, as Hyprland's dwindle layout would put it
const RL = {}
vm.runInNewContext(read("modules/overview/room/RoomLayout.js").replace(/^\.pragma library/m, ""), RL)
const desk = { x: 0, y: 0, w: 1920, h: 1080 }, tiled = more => RM.windows([client("0xa", 1, 12, 48, 942, 1020), client("0xb", 1, 966, 48, 942, 504), client("0xc", 1, 966, 564, 942, 504), client("0xd", 2, 12, 48, 1896, 1020)].concat(more || []), desk)
const T = tiled(), at = (o, a) => o && [o.x + 960 - o.w / 2, o.y + 540 - o.h / 2, o.w, o.h].map(Math.round).join(), spot = (held, ws, x, y, free = true, w = T) => { const p = RL.spot(w, held, ws, x - 960, y - 540, free); return p && (p.own ? "own" : p.side + "@" + p.on) }
ok("each side of a window, and its middle for a tab", spot("0xd", 1, 60, 500) === "left@0xa" && spot("0xd", 1, 930, 500) === "right@0xa" && spot("0xd", 1, 480, 60) === "up@0xa" && spot("0xd", 1, 480, 1050) === "down@0xa" && spot("0xd", 1, 480, 560) === "tab@0xa")
ok("between two windows the nearer one counts, over its own place it stays", spot("0xd", 1, 1400, 557) === "down@0xb" && spot("0xa", 1, 100, 100) === "own" && spot("0xa", 3, 100, 100) === null)
ok("where splits follow the shape, only the sides that can be had", spot("0xd", 1, 930, 60, false) === "up@0xa" && spot("0xd", 1, 1000, 540, false) === "left@0xb")
const go = (held, ws, on, side, free = true, w = T) => RL.plan(w, held, ws, on, side, desk, free)
let p1 = go("0xd", 1, "0xa", "left")
ok("the window makes room and the hole is the other half", at(p1.hole) === "12,48,465,1020" && at(p1.rects["0xa"]) === "489,48,465,1020" && at(p1.rects["0xb"]) === "966,48,942,504", p1)
p1 = go("0xb", 1, "0xa", "down")
ok("on its own workspace the rest closes up first", at(p1.rects["0xc"]) === "966,48,942,1020" && at(p1.hole) === "12,564,942,504" && at(p1.rects["0xa"]) === "12,48,942,504", p1)
p1 = go("0xa", 2, "0xd", "tab", false)
ok("a tab takes no room; what is left turns to the shape of its space", at(p1.hole) === "12,48,1896,1020" && p1.hole.tabs === 2 && at(p1.rects["0xb"]) === "12,48,942,1020" && at(p1.rects["0xc"]) === "966,48,942,1020", p1)
const G = tiled([client("0xe", 2, 12, 48, 1896, 1020, { hidden: true, grouped: ["0xd", "0xe"] })].concat()), H2 = RM.windows([client("0xd", 2, 12, 48, 1896, 1020, { grouped: ["0xe", "0xd"] }), client("0xe", 2, 12, 48, 1896, 1020, { hidden: true, grouped: ["0xe", "0xd"] })], desk)
ok("a tab can be pulled out beside the others", G["0xe"] === undefined && spot("0xd", 2, 60, 500, true, H2) === "left@0xe" && at(go("0xd", 2, "0xe", "left", true, H2).hole) === "12,48,942,1020")
ok("nothing to join under a window that fills the screen", RL.spot(tiled([client("0xf", 1, 0, 0, 1920, 1080, { fullscreen: 1 })]), "0xd", 1, 0, 0, true) === null)

// the helper that does it: one line to Hyprland, and the focus and the pointer come back
if (hasProgram("python3")) {
    // what windows cost (tools/window-cost.py), on a small made-up /proc: 10 is a terminal that opened 11 and the browser 20,
    // which has a helper 21; a hundred ticks a second
    const proc = mkdtempSync(join(tmpdir(), "cost-"))
    const world = (name, rows) => {
        for (const [pid, parent, ticks, start, kib] of rows) {
            const at = join(proc, name, String(pid)); mkdirSync(at, { recursive: true })
            writeFileSync(join(at, "stat"), `${pid} (a (b) c) S ${parent} 0 0 0 0 0 0 0 0 0 ${ticks} 0 0 0 0 0 0 0 ${start} 0`)
            writeFileSync(join(at, "status"), `RssAnon:\t${kib} kB\nRssFile:\t999999 kB\nRssShmem:\t0 kB\n`)
        }
        return join(proc, name)
    }
    const code = `import importlib.util, json, sys
s = importlib.util.spec_from_file_location("c", sys.argv[1]); c = importlib.util.module_from_spec(s); s.loader.exec_module(c)
c.TICK = 100
c.PROC = sys.argv[2]; a = c.table(); c.PROC = sys.argv[3]; b = c.table()
print(json.dumps(c.costs({10, 20, 99}, a, b, 2.0)))`
    const one = world("a", [[10, 1, 100, 5, 0], [11, 10, 0, 6, 0], [20, 10, 50, 7, 0], [21, 20, 10, 8, 0]])
    const two = world("b", [[10, 1, 120, 5, 1048576], [11, 10, 80, 6, 0], [20, 10, 150, 7, 524288], [21, 20, 9000, 9, 524288]])
    const said = spawnSync("python3", ["-I", "-c", code, join(root, "tools/window-cost.py"), one, two], { encoding: "utf8" })
    ok("a window costs what it and everything it started use, not another window it opened, and never the old count of a new process", Object.entries({ 10: [0.5, 1], 20: [0.5, 1], 99: [0, 0] }).every(([p, c]) => String((JSON.parse(said.stdout || "{}"))[p]) === String(c)), said)
    rmSync(proc, { recursive: true, force: true })

    // and the whole computer: a real network card and disk count, a tunnel and a partition on top of them do not
    const pc = mkdtempSync(join(tmpdir(), "machine-"))
    for (const d of ["proc/net", "sys/class/net/eth0/device", "sys/class/net/tun0", "sys/block/sda/device", "sys/block/dm-0", "sys/class/drm/card1/device"]) mkdirSync(join(pc, d), { recursive: true })
    writeFileSync(join(pc, "proc/net/dev"), "Inter-| Receive\n face |bytes\n  eth0: 1000 1 0 0 0 0 0 0 500 1 0 0 0 0 0 0\n  tun0: 900 1 0 0 0 0 0 0 900 1 0 0 0 0 0 0\n")
    writeFileSync(join(pc, "proc/diskstats"), " 8 0 sda 1 0 10 0 1 0 20 0 0 0 0\n 8 1 sda1 1 0 10 0 1 0 20 0 0 0 0\n 253 0 dm-0 1 0 10 0 1 0 20 0 0 0 0\n")
    writeFileSync(join(pc, "sys/class/drm/card1/device/gpu_busy_percent"), "37\n")
    const machine = spawnSync("python3", ["-I", "-c", code.split("c.TICK")[0] + `c.PROC, c.SYS = sys.argv[2] + "/proc", sys.argv[2] + "/sys"
print(json.dumps([c.moved(), c.graphics()])); c.SYS = "/nowhere"; print(json.dumps([c.moved(), c.graphics()]))`, join(root, "tools/window-cost.py"), pc], { encoding: "utf8" })
    ok("network and disk count once, graphics says when it cannot tell", machine.stdout === "[[1500, 15360], 0.37]\n[[0, 0], -1.0]\n", machine)
    rmSync(pc, { recursive: true, force: true })

    const box = mkdtempSync(join(tmpdir(), "place-check-"))
    try {
        const set = (list, bool = true) => writeFileSync(join(box, "hyprctl"), `#!/usr/bin/env python3
import json, sys
a = sys.argv[1:]
if a[0] == "eval": open(${JSON.stringify(join(box, "log"))}, "a").write(a[1] + "\\n"); print("ok"); sys.exit()
print(json.dumps({"clients": json.loads(${JSON.stringify(JSON.stringify(list))}), "activewindow": {"address": "0xa"}, "activeworkspace": {"id": 1}, "cursorpos": {"x": 7, "y": 8}, "getoption": {"bool": ${bool ? "True" : "False"}}}[a[1]]))
`, { mode: 0o755 })
        const run = mode => { writeFileSync(join(box, "log"), ""); const r = spawnSync("python3", ["-I", join(root, "tools/overview-place.py"), "0xb", "2", mode], { encoding: "utf8", env: Object.assign({}, process.env, { PATH: box + ":" + process.env.PATH }) }); return { code: r.status, log: readFileSync(join(box, "log"), "utf8").trim().split("\n") } }
        const order = (line, ...parts) => parts.reduce((from, p) => from < 0 ? -1 : line.indexOf(p, from), 0) >= 0
        set([client("0xa", 1, 0, 0, 900, 900), client("0xb", 2, 0, 0, 900, 900, { grouped: [] }), client("0xd", 2, 910, 0, 900, 900, { grouped: [] })])
        let r = run("left@0xd")
        ok("beside a window: float it, focus the other, choose the side, tile it, then focus and pointer back, in one line", r.code === 0 && r.log.length === 1 && order(r.log[0], 'float({ action = "enable"', 'focus({ window = "address:0xd"', "preselect l", 'float({ action = "disable"', 'focus({ window = "address:0xa"', "cursor.move({ x = 7, y = 8 })") && !/use_active_for_splits/.test(r.log[0]), r)
        ok("a place Hyprland did not give is reported, not claimed", run("right@0xd").code === 4)
        set([client("0xa", 1, 0, 0, 900, 900), client("0xb", 2, 0, 0, 1800, 900, { grouped: ["0xd", "0xb"] }), client("0xd", 2, 0, 0, 1800, 900, { grouped: [] })], false)
        r = run("tab@0xd")
        ok("as a tab: into the other's group, also where splits follow the pointer", r.code === 0 && order(r.log[0], "use_active_for_splits = true", "group.toggle", "preselect r", 'into_group = "left"', "use_active_for_splits = false") && run("tab@0xzz").code === 2, r)
    } finally { rmSync(box, { recursive: true, force: true }) }
}

// ── the rules ──
const V = {}, files = ["RoomActions", "RoomBackdrop", "RoomDrop", "RoomFoot", "RoomLine", "RoomKeys", "RoomMotion", "RoomOverview", "RoomPicture", "RoomPlace", "RoomSearch", "RoomWindow"]
vm.runInNewContext(read("services/state/StateValidator.js").replace(/^\.pragma library/m, "").replace(/^\.import.*$/mg, ""), V)
ok("the room is the default and the cards stay a choice", /overviewLook: "room"/.test(read("services/state/LayoutState.qml")) && JSON.stringify(V.enums.overviewLook) === '["room","canvas"]' && /overviewLook/.test(read("modules/customizer/InkBackdropCard.qml")))
ok("no canvas the size of the screen, no timer that repeats", files.every(f => !/\bCanvas \{|repeat: true/.test(read(`modules/overview/room/${f}.qml`))))
ok("the clock runs only while something moves", /FrameAnimation \{[^}]*running: motion\.awake && motion\.ov\.running/.test(read("modules/overview/room/RoomMotion.qml")))
ok("the frame, its notches and its widgets stay in view: every shader of the room keeps to what the frame leaves open", ["overview-sheet.frag", "overview-room.frag", "overview-line.frag"].every(f => /texture\(opening, /.test(read("components/shaders/" + f))) && /outline: contour\.cut\(0\)/.test(read("modules/WorkspaceOverview.qml")))
ok("over a full-screen window the room takes the whole screen", /bezelWidth > 0 && !root\.covered \? win\.inside : null/.test(read("modules/WorkspaceOverview.qml")))
ok("standing still, the room and the search ring are kept as pictures: the music's line and the numbers do not draw every window again",
    /kept: root\.phase === "room" && !motionItem\.awake && !root\.drag\n\s+layer\.enabled: kept/.test(read("modules/overview/room/RoomOverview.qml")) && /parent: stage\.kept \? root : stage/.test(read("modules/overview/room/RoomOverview.qml"))
    && /layer\.enabled: !root\.inking && root\.on === 1/.test(read("modules/overview/room/RoomSearch.qml")))
ok("a window's picture is never read larger than the screen shows it", /k: Math\.min\(Screen\.devicePixelRatio, most/.test(read("modules/overview/room/RoomWindow.qml")))
ok("the music line runs only while music plays or it is still fading", /InkClock \{ live: line\.wanted && \(line\.playing \|\| line\.shown > 0\)/.test(read("modules/overview/room/RoomLine.qml")) && !/VisualsStage/.test(read("modules/overview/room/RoomBackdrop.qml")))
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
    property point rested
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
        ["a click on the window it found walks in", () => { root.said = []; ov.query = "comet" }, () => ov.foundWs === 3 && root.calm],
        ["(clicked)", () => { const p = root.middle("0x3a"); ov.actions.press(p.x, p.y, Qt.LeftButton); ov.actions.release(p.x, p.y, Qt.LeftButton) }, () => root.told("focus 0x3a")],
        ["back to the first one", () => { ov.query = ""; root.key(Qt.Key_Home) }, () => ov.frontId === 1 && root.calm],
        ["the pointer finds the window under it", () => { const p = root.middle("0x1b"); ov.actions.move(p.x, p.y, 0) }, () => ov.hoverAddr === "0x1b" && root.calm],
        ["picked up", () => { const p = root.middle("0x1b"); ov.actions.press(p.x, p.y, Qt.LeftButton); ov.actions.move(p.x + 20, p.y, 0) }, () => ov.heldAddr === "0x1b" && ov.dropWs === -1],
        ["carried to another workspace", () => { const p = ov.motion.planes[2], d = 1 + p[2] / (1500 * ov.width / 1920); ov.actions.move(Math.min(ov.width - 20, ov.width / 2 + p[0] / d), ov.height / 2 + p[1] / d, 0) }, () => ov.dropWs === 2 && ov.dropMode === "tab" && ov.dropOn === "0x2a" && ov.plan.hole.tabs === 2],
        ["let go there", () => ov.actions.release(ov.pointer.x, ov.pointer.y, Qt.LeftButton), () => root.told("move 0x1b 2 tab@0x2a") && ov.landing],
        ["it waits in its place until Hyprland has moved it", () => root.moved("0x1b", 2), () => ov.drag === null && ov.wins["0x1b"].ws === 2 && root.calm],
        ["an agent that waits steps forward", () => { ov.asks = { addr: "0x1b", app: "Agent", text: "Shall I?" } }, () => ov.motion.poses["0x1b"][6] < -200 * ov.width / 1920 && root.calm],
        ["what a window costs is measured, and shared by the windows of one process", () => {}, () => { const c = ov.costs.of(ov.wins["0x2a"]); return c !== null && c[0] >= 0 && c[1] > 0 && c[2] === 2 && ov.costs.of(ov.wins["0x1a"]) === null }],
        ["without a frame no edge rises", () => {}, () => ov.costs.machine !== null && ov.costs.machine.total > 0 && !Ui.framePoints[ov.outputName]],
        ["the frame's lower edge rises under the computer's numbers, clear of a notch, and stands still again",
            () => { ov.frame = { x0: 12, y0: 40, x1: ov.width - 12, y1: ov.height - 12, outline: "", below: [{ x0: 0, x1: ov.width * 0.11 }] } },
            () => { const p = Ui.framePoints[ov.outputName]; return Boolean(p) && p.rises[0] === 0 && p.rises.slice(1, 3).some(v => v > 1) && p.rises.every(v => v >= 0 && v <= 88) && p.xs.every((x, i) => i === 0 || x > p.xs[i - 1]) && !p.moving }],
        ["and lets go of it", () => { ov.frame = null }, () => !Ui.framePoints[ov.outputName]],
        ["Space brings the window under the pointer close, and nothing else moves on", () => { ov.selectedId = 2; ov.hoverAddr = "0x2a"; root.key(Qt.Key_Space) }, () => ov.nearAddr === "0x2a" && ov.motion.poses["0x2a"][7] === ov.wins["0x2a"].w && ov.motion.poses["0x2a"][3] === 0 && ov.motion.poses["0x1b"][9] < 0.4 && root.calm],
        ["an arrow brings the next one, of the next workspace too", () => root.key(Qt.Key_Right), () => ov.nearAddr !== "0x2a" && ov.nearAddr !== "" && ov.wins[ov.nearAddr].ws === ov.frontId && root.calm],
        ["Escape puts it back, the room stays", () => root.key(Qt.Key_Escape), () => ov.nearAddr === "" && ov.open && root.calm],
        ["the right button held does the same", () => { const p = root.middle("0x3a"); ov.selectedId = 3; root.rested = p }, () => ov.frontId === 3 && root.calm],
        ["(held)", () => { const p = root.middle("0x3a"); ov.actions.press(p.x, p.y, Qt.RightButton) }, () => ov.nearAddr === "0x3a" && root.calm],
        ["(let go)", () => { root.said = []; ov.actions.release(ov.pointer.x, ov.pointer.y, Qt.RightButton) }, () => ov.nearAddr === "" && root.said.length === 0 && root.calm],
        ["over a side of a window the others make room", () => { ov.selectedId = 2; root.key(Qt.Key_Home) }, () => ov.frontId === 1 && root.calm],
        ["(carried there)", () => { ov.clients = ov.clients.concat([{ address: "0x1c", class: "zen", title: "Wiki", workspace: { id: 1 }, at: [24, 56], size: [920, 980], mapped: true, focusHistoryID: 5 }, { address: "0x1d", class: "zen", title: "Notes", workspace: { id: 1 }, at: [968, 56], size: [928, 980], mapped: true, focusHistoryID: 6 }]) }, () => ov.motion.poses["0x1d"] && root.calm],
        ["on its own workspace too", () => { root.said = []; const p = root.middle("0x1c"), q = root.middle("0x1d"); ov.actions.press(p.x, p.y, Qt.LeftButton); ov.actions.move(p.x + 20, p.y, 0); if (ov.dropWs !== -1) root.fail("own place"); root.rested = Qt.point(q.x + 0.4 * (q.x - p.x), q.y); ov.actions.move(root.rested.x, root.rested.y, 0) }, () => ov.dropMode === "right" && ov.dropOn === "0x1d" && ov.plan.hole.x > ov.plan.rects["0x1d"].x && Math.abs(ov.motion.poses["0x1d"][7] - ov.plan.rects["0x1d"].w * ov.fitOf(1)) < 1 && root.calm],
        ["Escape puts it back", () => { root.key(Qt.Key_Escape); ov.clients = ov.clients.filter(c => c.address !== "0x1c" && c.address !== "0x1d") }, () => ov.plan === null && ov.dropOn === "" && root.said.length === 0 && root.calm],
        ["Escape lets go of a window, and the button coming up does nothing", () => { root.said = []; const p = root.middle("0x1b"); ov.selectedId = 2; ov.actions.press(p.x, p.y, Qt.LeftButton); ov.actions.move(p.x + 60, p.y, 0); root.key(Qt.Key_Escape); ov.actions.release(p.x + 60, p.y, Qt.LeftButton) }, () => ov.drag === null && ov.open && root.said.length === 0 && root.calm],
        ["a second Delete goes on to the next window, not to the focused one", () => { ov.focusedAddress = "0x2a"; root.key(Qt.Key_Home); root.key(Qt.Key_Right); root.key(Qt.Key_Down); root.key(Qt.Key_Delete) }, () => root.said.filter(s => /^close/.test(s)).length === 1 && ov.pickAddr !== "" && !root.told("close " + ov.pickAddr)],
        ["Enter walks in", () => { ov.asks = null; ov.keyWin = ""; root.key(Qt.Key_Return) }, () => root.told("go 2") && ov.phase === "closing"],
        ["opened again halfway, it turns around where it is", () => { const n = ov.motion.n; ov.open = true; if (Math.abs(n - ov.motion.n) > 0.001) root.fail("jumped") }, () => root.calm && ov.motion.n === 0],
        ["closes to nothing", () => { ov.open = false }, () => ov.phase === "idle" && !ov.motion.awake && !ov.shown && ov.clock === 0 && Object.keys(ov.motion.poses).length === 0 && Object.keys(ov.costs.byPid).length === 0],
        ["a key pressed while it opens turns only afterwards", () => { ov.open = true; root.key(Qt.Key_Left); if (ov.phase !== "waiting") root.fail("not waiting") }, () => root.calm && ov.motion.n === 0],
        ["closed again", () => { ov.open = false }, () => ov.phase === "idle"],
        ["with less motion it is there at once", () => { ShellState.set("theme", "reducedMotion", true); ov.open = true }, () => root.calm && ov.motion.n === 0 && ov.dustSteps === 0],
        ["and gone at once", () => { ov.open = false }, () => ov.phase === "idle"],
        ["an empty desktop opens too", () => { ShellState.set("theme", "reducedMotion", false); ov.clients = []; ov.open = true }, () => root.calm],
        ["and closes", () => root.key(Qt.Key_Escape), () => ov.phase === "idle"]
    ]
    FloatingWindow {
        implicitWidth: 1920; implicitHeight: 1080; visible: true
        RoomOverview {
            id: ov
            anchors.fill: parent
            activeId: 1
            onCloseRequested: open = false
            onFocusWindow: addr => root.said.push("focus " + addr)
            onGoWorkspace: id => { root.said.push("go " + id); open = false }
            onMoveWindow: (addr, ws, mode) => root.said.push("move " + addr + " " + ws + " " + mode)
            onCloseWindowRequested: addr => root.said.push("close " + addr)
            focusedAddress: "0x1a"
            takenIds: [1, 2, 3, 4]
            workspaces: [{ id: 1, name: "code" }, { id: 2, name: "studio" }, { id: 3, name: "music" }, { id: 4, name: "4" }]
            clients: [
                { address: "0x1a", class: "kitty", title: "nvim", workspace: { id: 1 }, at: [24, 56], size: [920, 980], mapped: true, focusHistoryID: 0 },
                { address: "0x1b", class: "zen", title: "Hyprland", workspace: { id: 1 }, at: [968, 56], size: [928, 980], mapped: true, focusHistoryID: 1 },
                { address: "0x2a", class: "blender", title: "Workshop.blend", workspace: { id: 2 }, at: [24, 56], size: [1872, 980], mapped: true, focusHistoryID: 2, pid: ${process.pid} },
                { address: "0x3a", class: "mpv", title: "Low Orbit - Comet", workspace: { id: 3 }, at: [24, 56], size: [1872, 980], mapped: true, focusHistoryID: 3, pid: ${process.pid} }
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
