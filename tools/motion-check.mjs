#!/usr/bin/env node
// motion-check — pure motion rules in components/MotionText.js (round 2:
// R1 decode labels, R3 snap line, R5 in-place status). Run: node tools/motion-check.mjs  (exit 1 on failure)
import { readFileSync, readdirSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const M = {}
vm.runInNewContext(readFileSync(root + "components/MotionText.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(M, { decodeFrame, decodeDurationMs, snapEdges, connectOutcomeResult, wifiStatus, rollPlan, rollDirection, lapDash, revealCells })", { M, Math, String, Number })
let fails = 0
const ok = (n, c, got) => { if (!c) { fails++; console.log("FAIL " + n + (got === undefined ? "" : "  got: " + JSON.stringify(got))) } }
const zero = () => 0   // deterministic "random": always the first glyph

// R1 decode: resolves left to right, keeps separators, same length as the target at every frame
const T = "SYS.STATUS // LOAD"
ok("start: nothing resolved, separators kept", M.decodeFrame(T, 0, zero) === "AAA.AAAAAA // AAAA", M.decodeFrame(T, 0, zero))
ok("end: fully resolved", M.decodeFrame(T, M.decodeDurationMs(T), zero) === T)
ok("length never changes", [0, 50, 120, 300].every(t => M.decodeFrame(T, t, Math.random).length === T.length))
const mid = M.decodeFrame(T, M.decodeDurationMs(T) / 2, zero)
ok("midway: a resolved prefix, a scrambled tail", mid.startsWith("SYS") && mid.endsWith("AAAA"), mid)
ok("whole decode stays short (<= 420 ms)", M.decodeDurationMs("[!] SYS.STATUS // LOAD AND A VERY LONG LABEL") <= 420)
ok("empty text is instant", M.decodeDurationMs("") === 0 && M.decodeFrame("", 0, zero) === "")

// R3 snap line: the edge in the direction of travel leads, the other trails
const r = M.snapEdges(0, 20, 48, 68, 200)
ok("moving right: right edge leads", r.rightMs < r.leftMs && r.leftMs === 200, r)
const l = M.snapEdges(48, 68, 0, 20, 200)
ok("moving left: left edge leads", l.leftMs < l.rightMs && l.rightMs === 200, l)
ok("no move: no animation", M.snapEdges(0, 20, 0, 20, 200).leftMs === 0)

// R5 in-place status for the Wi-Fi row
// nmcli's exit code decides (NetworkService sets lastError right after clearing connectingSsid; the row reads it after)
ok("matching request success = ok", M.connectOutcomeResult({ id: 7, target: "Home", error: "" }, 7, "Home") === "ok")
ok("matching request error = fail", M.connectOutcomeResult({ id: 7, target: "Home", error: "Failed to connect" }, 7, "Home") === "fail")
ok("superseded request id is ignored", M.connectOutcomeResult({ id: 8, target: "Other", error: "" }, 7, "Home") === "")
ok("another row outcome is ignored", M.connectOutcomeResult({ id: 7, target: "Other", error: "Failed" }, 7, "Home") === "")
ok("missing request id is ignored", M.connectOutcomeResult({ id: 0, target: "Home", error: "" }, 0, "Home") === "")
const s = (o) => M.wifiStatus(Object.assign({ busy: false, active: false, signal: 62, result: "" }, o))
ok("busy shows a working mark in signal", s({ busy: true }).role === "signal" && s({ busy: true }).text.length > 0, s({ busy: true }))
ok("ok result shows OK in nominal", s({ result: "ok", active: true }).text === "OK" && s({ result: "ok" }).role === "nominal")
ok("fail result shows [!] FAIL in warning", s({ result: "fail" }).text === "[!] FAIL" && s({ result: "fail" }).role === "warning")
ok("rest: Connected / signal %", s({ active: true }).text === "Connected" && s({}).text === "62%", [s({ active: true }), s({})])

// R2 rolling digits: only changed digits roll; anything else (length change, letters) swaps instantly
const p = M.rollPlan("10:59 AM", "11:00 AM")
ok("changed digits roll, unchanged stay", p.map(c => c.roll ? 1 : 0).join("") === "01011000", p.map(c => c.roll ? 1 : 0).join(""))
ok("plan carries the new characters", p.map(c => c.ch).join("") === "11:00 AM")
ok("AM -> PM letters swap, no roll", !M.rollPlan("11:59 AM", "12:00 PM")[6].roll)
ok("length change: nothing rolls", M.rollPlan("VOL 9%", "VOL 10%").every(c => !c.roll))
ok("first value: nothing rolls", M.rollPlan("", "VOL 42%").every(c => !c.roll))
ok("rightmost changed digit settles last (stagger grows to the right)", (() => { const q = M.rollPlan("VOL 19%", "VOL 20%"); return q[4].delay < q[5].delay })(), M.rollPlan("VOL 19%", "VOL 20%"))
ok("direction: up when the number grows", M.rollDirection("VOL 19%", "VOL 20%") === 1 && M.rollDirection("VOL 20%", "VOL 19%") === -1)
ok("direction: clock always counts up across midnight-style wraps", M.rollDirection("11:59", "12:00") === 1)

// R9 one lap of light: a single dash travels exactly once around the outline
const d = M.lapDash(100, 20, 24, 2)
ok("lap: one dash, gap fills the rest of the perimeter", d.pattern[0] === 12 && d.pattern[0] + d.pattern[1] === 120, d)
ok("lap: travels one perimeter (in stroke units)", d.travel === 120, d)
ok("lap: dash never longer than a quarter of the outline", M.lapDash(20, 10, 40, 1).pattern[0] <= 15, M.lapDash(20, 10, 40, 1))
ok("lap: empty outline does nothing", M.lapDash(0, 0, 24, 2).travel === 0)

// R4 pixel reveal: cells sweep away from the anchor edge, the panel's cut corners stay uncovered, the whole thing is short
const rv = M.revealCells(160, 96, 16, 16, true, zero)
ok("grid covers the panel", rv.cells.length > 0 && rv.cells.every(c => c.x >= 0 && c.y >= 0 && c.x < 160 && c.y < 96))
ok("cut corners left uncovered", !rv.cells.some(c => c.x === 0 && c.y === 0) && !rv.cells.some(c => c.x === 144 && c.y === 80), rv.cells.slice(0, 3))
ok("rows nearer the anchor edge go first (from top)", (() => { const a = rv.cells.find(c => c.y === 0), b = rv.cells.find(c => c.y === 80); return a.delay < b.delay })())
const up = M.revealCells(160, 96, 16, 0, false, zero)
ok("from bottom: bottom row first", up.cells.find(c => c.y === 80).delay < up.cells.find(c => c.y === 0).delay)
ok("no cut: every cell present", up.cells.length === 60, up.cells.length)
ok("whole reveal stays short (<= 360 ms) even for tall panels", M.revealCells(430, 900, 16, 8, true, Math.random).totalMs <= 360)
ok("empty panel: nothing to do", M.revealCells(0, 0, 16, 0, true, zero).cells.length === 0)

// a thing that only reacts (a Behavior, a Transition) takes one of Theme's six lengths: tap, quick, move, panel, slow, scene. What
// keeps lengths of its own is listed below, file by file with the exact numbers: a new one fails here until it takes a name or is added
// on purpose. Staged scenes are animations outside these two, and not looked at
const ladder = [...readFileSync(root + "services/Theme.qml", "utf8").matchAll(/readonly property int anim(Tap|Quick|Move|Panel|Slow|Scene): animMs\((\d+)\)/g)].map(m => Number(m[2]))
ok("six lengths, each clearly longer than the one before", ladder.length === 6 && ladder.every((n, i) => !i || n / ladder[i - 1] >= 1.2), ladder)
const own = {
    // a Timer or another check counts along
    "modules/apart/ApartStage.qml": [380, 220, 300], "modules/bar/DynamicPillHost.qml": [160, 160], "modules/bar/ExpanderModule.qml": [160, 140],
    "modules/essentials/PolkitDialog.qml": [160], "modules/notif/NotifToasts.qml": [220, 180, 140, 140, 120],
    "modules/widgets/frame/FrameOver.qml": [200], "modules/widgets/frame/FramePanels.qml": [180],
    // the pet moves like an animal, not like a panel
    "modules/DeskPet.qml": [500, 700, 620], "modules/pet/PetBody.qml": [110], "modules/pet/PetQuirks.qml": [420, 520],
    // slow on purpose: a picture, a colour or a line of a song that drifts to its next state instead of answering a hand
    "modules/IdleDim.qml": [600], "modules/inkline/InklinePicture.qml": [520, 50], "modules/launcher/InkformPull.qml": [1100],
    "modules/music/AlbumDisc.qml": [1200], "modules/music/AlbumView.qml": [1200], "modules/music/LyricsView.qml": [550],
    "modules/music/MusicStage.qml": [700], "modules/music/SongArt.qml": [600, 600], "modules/skins/SkinInk.qml": [700, 700, 700, 700, 700],
    "modules/sleeper/AshLayer.qml": [900], "modules/visuals/VisualsScreen.qml": [700], "modules/visuals/VisualsStage.qml": [900, 900, 900],
    "modules/widgets/WidgetShadows.qml": [500], "modules/overview/room/RoomLine.qml": [600, 1200], "modules/widgets/lyrics/LyricsSheet.qml": [550],
    "components/FrameFx.qml": [1400],
}
// comments and strings become spaces, so a brace or a number inside them doesn't count and the line numbers stay right
const bare = s => s.replace(/"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|`(?:\\.|[^`\\])*`|\/\/[^\n]*|\/\*[\s\S]*?\*\//g, m => m.replace(/[^\n]/g, " "))
// every length written as a number in a Behavior or a Transition, over as many lines as the block takes: [[line, ms], …]
function literalLengths(source) {
    const s = bare(source), found = []
    for (const m of s.matchAll(/\b(?:Behavior\s+on\s+[\w.]+|Transition)\s*\{/g)) {
        const from = m.index + m[0].length - 1
        let depth = 0, to = from
        for (; to < s.length; to++) if (s[to] === "{") depth++; else if (s[to] === "}" && !--depth) break
        const block = s.slice(from, to)
        for (const d of block.matchAll(/\bduration\s*:\s*((?:[^\n;}]|\n\s*[?:])*)/g))
            for (const n of d[1].matchAll(/(?<![\w.])\d+(?:\.\d+)?/g))
                if (Number(n[0]) > 0) found.push([s.slice(0, from + d.index).split("\n").length, Number(n[0])])
    }
    return found
}
const ms = source => literalLengths(source).map(x => x[1]).join()
ok("finds a length on one line", ms("Behavior on x { NumberAnimation { duration: Theme.animMs(140) } }") === "140")
ok("finds a length on a later line", ms("Behavior on x {\n  NumberAnimation {\n    duration: Theme.animMs(140)\n  }\n}") === "140")
ok("finds a long length, a bare one and both sides of a choice", ms("Transition { A { duration: Theme.animMs(900) } B { duration: 75 } C { duration: on\n ? 0\n : Theme.animMs(260) } }") === "900,75,260")
ok("finds the steps of a sequence and what runs next to it", ms("Transition { SequentialAnimation { A { duration: 90 } } A { duration: 60 } }") === "90,60")
ok("leaves named lengths, comments and what stands outside alone", ms("Behavior on x { A { duration: Theme.animQuick /* 140 */ } } // duration: 9\\nA { duration: 70 }") === "")
const stray = [], gone = []
const seen = new Set()
for (const dir of ["modules", "components"]) for (const f of readdirSync(root + dir, { recursive: true }).map(String)) {
    if (!f.endsWith(".qml")) continue
    const rel = (dir + "/" + f).replaceAll("\\", "/"), left = [...(own[rel] || [])]
    seen.add(rel)
    for (const [line, n] of literalLengths(readFileSync(root + rel, "utf8"))) {
        const at = left.indexOf(n)
        if (at < 0) stray.push(rel + ":" + line + " " + n); else left.splice(at, 1)
    }
    if (left.length) gone.push(rel + " " + left)
}
ok("what reacts uses Theme.animTap … animScene", stray.length === 0, stray.slice(0, 8))
ok("the list above has nothing that is gone", gone.length === 0 && Object.keys(own).every(f => seen.has(f)), [...gone, ...Object.keys(own).filter(f => !seen.has(f))])

console.log(fails ? fails + " failing" : "all cases pass")
process.exit(fails ? 1 : 0)
