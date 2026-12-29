#!/usr/bin/env node
// player-check — the full-screen music player (modules/music): where things go in every window, the record's needle, the
// water, the loudness of a song (tools/song-loudness.py), its setting and files, and the whole player opened offscreen.
import { readFileSync, readdirSync, existsSync, mkdtempSync, mkdirSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { join } from "node:path"
import { tmpdir } from "node:os"
import { fileURLToPath } from "node:url"
import { spawnSync } from "node:child_process"
import vm from "node:vm"
import { isNoDesktopWarning } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = p => readFileSync(join(root, p), "utf8")
let n = 0, failed = 0
const ok = (cond, name) => { n++; if (!cond) { failed++; console.log("FAIL " + name) } }
const near = (a, b, d = 0.01) => Math.abs(a - b) <= d
const M = {}; vm.createContext(M); vm.runInContext(read("modules/music/InkMath.js").replace(/^\.pragma library\s*/m, ""), M)

// ── where things go ──
for (const [w, h] of [[1920, 1080], [1920, 1044], [960, 640], [960, 1044], [640, 1080], [1300, 700], [2560, 1440], [3440, 1440], [1200, 1000], [1201, 1000]]) for (const glass of [false, true]) {
    const s = M.shape(w, h, glass), at = `${w}x${h}${glass ? " glass" : ""}`
    ok(s.x >= 0 && s.x + s.w <= w && s.w >= 400 * s.k / 1, at + ": the words are inside the window")
    ok(s.title < s.tabs && s.tabs < s.body && s.body + s.bodyH <= s.controls && s.controls + 64 * s.k <= (glass ? h : s.line) + 0.5 && s.line + 96 * s.k <= h, at + ": nothing lies over the next thing " + JSON.stringify(s))
    ok(s.bodyH >= 90, at + ": room for the words: " + s.bodyH)
    const r = s.record, right = (r.x + M.RIM) * r.unit, low = (r.y + M.RIM) * r.unit
    ok(s.wide ? right <= s.x : low <= s.title && (r.y - M.LABEL) * r.unit > -20, at + ": the record stays clear of the words")
    const c = s.water, x0 = (960 + c.side * 1500 / 9 - 312.5 + c.x) * c.unit, x1 = x0 + 625 * c.unit
    ok(x0 >= 0 && x1 <= (s.wide ? s.x : w) && (106 + c.y) * c.unit >= 0, at + ": the cover stands in the picture")
}
{
    const s = M.shape(1920, 1080, false)
    ok(s.k === 1 && s.x === 1270 && s.record.unit === 1 && s.record.x === 330 && s.record.y === 590 && s.water.x === 0, "at 1920 x 1080 it is the design itself")
}
// ── the record, the water ──
ok(M.needle(0) === M.FIRST && M.needle(1) === M.LAST && M.needle(7) === M.LAST && near(M.groove(M.needle(0.37)), 0.37), "the needle goes from the first groove to the last, and a groove knows its moment")
for (let p = 0; p <= 1; p += 0.1) { const r = M.needle(p), a = M.arm(r); ok(near(Math.hypot(a.x, a.y), r) && near(Math.hypot(a.x - M.PIVOT[0], a.y - M.PIVOT[1]), M.ARM), "the arm reaches the groove at " + p.toFixed(1)) }
ok(M.onWater(618, 400, -2.05) === null && M.onWater(618, 650, -2.05) === null && M.onWater(1200, 300, -2.05) === null, "the sky and the cover are not water")
ok(near(M.onWater(960, 1048, -2.05)[1], 3) && M.onWater(960, 1048, -2.05)[0] === 0, "a touch lands where the shader draws it")
ok(M.look("bars") === "record" && M.look(undefined) === "record" && M.after("record") === "water" && M.after("glass") === "record", "the looks, one after the other")

// ── loudness ──
{
    const u = M.unknown(), h = M.heard(u, 120, 120, 0.8), few = M.heard(u, 238, 400, 2)
    ok(u.length === 240 && u.every(v => v === -1) && h[120] === 0.8 && h[119] === -1 && u[120] === -1 && few[239] === 1 && few[238] === 1 && few[237] === -1 && few.length === 240, "a stream fills in where it plays")
    ok(M.clean(u) === null && M.clean([1]) === null && M.clean("x") === null && M.clean(h.map(v => Math.abs(v))) !== null, "only 240 numbers count")
    ok(M.glow([0, 0, 0, 255]) === null && M.glow([200, 180, 160, 255])[0] === 1 && near(M.glow([200, 180, 160, 255])[2], 0.8), "a pale cover gives its own pale light")
    const py = `import importlib.util as u, json, sys, array, math
s = u.spec_from_file_location("m", sys.argv[1]); m = u.module_from_spec(s); s.loader.exec_module(m)
a = array.array("h", [int((800 if i < 48000 else 16000) * math.sin(i / 3)) for i in range(96000)])
l = m.levels(a); e = m.levels(array.array("h", [int(9000 * math.sin(i / 3)) for i in range(96000)]))
print(json.dumps([len(l), min(l), max(l), sum(l[:119]) / 119, sum(l[121:]) / 119, min(e), m.levels(array.array("h", [0] * 999)), m.levels(array.array("h", [1])), m.find("file", "relative.mp3"), m.find("file", "file:///no/such%20file.mp3"), m.find("mpd", "http://radio.example/x")]))`
    const res = spawnSync("python3", ["-I", "-c", py, join(root, "tools/song-loudness.py")], { encoding: "utf8" })
    let r = []; try { r = JSON.parse(res.stdout) } catch (e) { console.log(res.stderr) }
    ok(r[0] === 240 && r[1] >= 0 && r[2] <= 1 && r[3] < 0.2 && r[4] > 0.9, "a quiet half and a loud half: " + JSON.stringify(r.slice(0, 5)))
    ok(r[5] > 0.5 && r[6]?.every(v => v === 0) && r[7] === null, "an even song stays high, silence is flat, a click is no song")
    ok(r[8] === "" && r[9] === "" && r[10] === "", "only files that are there")
    ok(spawnSync("python3", ["-I", join(root, "tools/song-loudness.py"), "url", "x"], { encoding: "utf8" }).status === 2, "it knows two kinds of names")
}

// ── its setting, its files ──
{
    const V = {}; vm.createContext(V)
    const src = read("services/state/StateValidator.js")
    ok(/var player = \{ look: \["record", "water", "glass"\] \}/.test(src) && JSON.stringify(M.LOOKS) === '["record","water","glass"]', "the setting takes the looks there are")
    ok(/player: \{ look: "record" \}/.test(read("services/state/LayoutState.qml")), "it begins with the record")
    for (const l of M.LOOKS) ok(existsSync(join(root, `components/shaders/player-${l}.frag.qsb`)) && existsSync(join(root, `modules/music/Look${l[0].toUpperCase() + l.slice(1)}.qml`)), l + " has its shader and its file")
    const files = readdirSync(join(root, "modules/music")).filter(f => f.endsWith(".qml")), all = files.map(f => read("modules/music/" + f)).join("\n")
    ok(!/component [A-Z]\w*:/.test(all), "no inline components: a running shell can't reload them")
    ok(!/FrameAnimation|activePlayer\.position/.test(all), "nothing of its own runs on every frame, and the time comes from MprisService")
}
if (!failed) console.log("PASS player cases (" + n + ")")

// ── offscreen ──
const dir = mkdtempSync(join(tmpdir(), "player-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.music

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    property int at: 0
    QtObject {
        id: song
        property bool playing: true
        property bool hasPlayer: true
        property bool canSeek: true
        property bool canShuffle: true
        property bool canLoop: true
        property bool shuffle: false
        property int loopStatus: 0
        property var activePlayer: ({ identity: "Test", metadata: ({}) })
        property string title: "A title that is much longer than the place there is for it in the window"
        property string artist: "Somebody"
        property string album: "An album"
        property url artUrl: ""
        property real length: 200
        property real position: 50
        property real sought: -1
        function now() { return position }
        function seekTo(s) { sought = s; position = s }
        function togglePlay() { playing = !playing }
        function next() { title = "Next" }
        function previous() { title = "Before" }
        function toggleShuffle() { shuffle = !shuffle }
        function cycleLoop() { }
    }
    QtObject {
        id: words
        property var synced: [{ t: 0, text: "one" }, { t: 60, text: "two" }, { t: 120, text: "three" }]
        property var plain: []
        property int index: 0
        property bool loading: false
        function playFrom(t) { return t }
    }
    FloatingWindow {
        implicitWidth: 1280; implicitHeight: 720; visible: true
        MusicStage { id: s; anchors.fill: parent; player: song; lyrics: words }
    }
    // the three pictures' own logic, without a card
    LookRecord { id: record; host: s; width: 1280; height: 720 }
    LookWater { id: water; host: s; width: 1280; height: 720 }
    LookGlass { host: s; width: 1280; height: 720 }
    Timer {
        interval: 400; running: true; repeat: true
        onTriggered: {
            const n = root.at++
            if (n === 0) {
                if (!s.plain || !s.awake) return root.fail("without a card it shows the cover, and it opens with its buttons")
                if (s.look !== "record" || Math.abs(s.progress - 0.25) > 0.01) return root.fail("begins: " + s.look + " " + s.progress)
                record.tick(0.1)
                if (!(record.turn > 0.05)) return root.fail("the record stands still: " + record.turn)
                water.touch(1000, 700, 1)
                if (water.rings.length !== 1) return root.fail("the water does not answer")
                water.touch(100, 100, 1)
                if (water.rings.length !== 1) return root.fail("the sky answers")
                s.setLook("water")
                if (s.look !== "water") return root.fail("the look: " + s.look)
                if (ShellState.set("layout", "player.look", "bars") === "") return root.fail("a wrong look was accepted")
                s.scrub(150)
                if (!s.scrubbing || s.pos !== 150 || song.sought !== -1) return root.fail("a drag seeks before it is let go")
                s.seekTo(150)
                if (s.scrubbing || song.sought !== 150) return root.fail("a drag does not seek")
                if (!s.listening) return root.fail("it does not listen to a song it can't read")
                for (let i = 0; i < 8; i++) s.loudness.hear(0.5)
                song.position = 153; s._place()                          // a few parts further, as in a short song
                s.loudness.hear(0.2)
                if (s.loudness.levels[180] !== 0.5 || s.loudness.levels[182] !== 0.5 || s.loudness.levels[183] !== -1) return root.fail("what is heard is not kept: " + s.loudness.levels.slice(178, 185))
                song.position = 20; s._place(); s.loudness.hear(0.9)
                if (s.loudness.levels[60] !== -1 || s.loudness.levels[183] !== 0.2) return root.fail("a jump fills what was not heard")
                // the equaliser: opened, a point, a shape, undo, a ready-made curve, and closed again
                s.toggleEq()
                const find = (o, name) => { if (o.toString().startsWith(name)) return o; for (const c of o.children || []) { const f = find(c, name); if (f) return f } return null }
                const eq = find(s, "EqPane"), E = EqualiserService
                if (!eq || E.editors !== 1) return root.fail("the equaliser does not open: " + eq + " " + E.editors)
                E.outputs = ({})
                if (E.output) {
                    if (eq.add(1000, 6) !== 0 || !E.on || E.points.length !== 1 || Math.abs(eq.curveAt(1000) - 6) > 0.1) return root.fail("a point: " + JSON.stringify(E.points))
                    eq.change(0, ["low", 100, 5, 0.7]); eq.undo()
                    if (E.points.length !== 0) return root.fail("undo: " + JSON.stringify(E.points))
                }
                eq.even(); if (!eq.note) return root.fail("Even out has nothing to go by and does not say so")
                E.setOn(false); s.toggleEq()
                if (E.editors !== 0 || E.wanted) return root.fail("it stays behind when it closes: " + E.editors)
            } else if (n >= 1 && n <= 4) s.setTab(n)
            else if (n === 5) { s.setTab(0); s.setLook("glass"); song.title = "Next" }
            else if (n === 6) {
                if (s.loudness.levels[180] !== -1) return root.fail("the next song has the last one's loudness")
                song.length = 0
                if (s.canSeek || s.progress !== 0 || s.listening) return root.fail("a stream can't be moved through, and is not listened to for its line")
                song.length = 200; song.playing = false
            } else if (n === 12) {
                if (s.moving || s.awake) return root.fail("paused and left alone it does not rest: " + s.moving + " " + s.awake)
                console.log("CHECK_OK player")
                Qt.quit()
            } else if (n === 7) s._rest = 0
        }
    }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", QT_QUICK_BACKEND: "software", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 30000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !isNoDesktopWarning(l) && !/(hyprland socket|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop)|ERROR|WARN scene:|qml:.*(Error|undefined)/i.test(l))
    if (!(out.includes("CHECK_OK player") && !out.includes("CHECK_FAIL") && bad.length === 0)) { failed++; console.log("FAIL player smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-30) }, null, 1)) }
    else console.log("PASS player smoke")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
