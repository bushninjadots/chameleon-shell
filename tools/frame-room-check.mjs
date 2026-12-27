#!/usr/bin/env node
// frame-room-check — widgets that hang from the screen frame: which shapes they may take (FrameShapes.js), where they find room
// round the windows and how they travel (FrameRoom.js), what the frame draws of them (Geometry.cutoutBays), and the wiring.
import { readFileSync } from "node:fs"
import vm from "node:vm"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url)), src = p => readFileSync(root + p, "utf8")
function lib(path, names, box = {}) {
    vm.runInNewContext(src(path).replace(/^\.pragma library/m, "").replace(/^\.import .*$/gm, "") + "\n;__out = { " + names.join(", ") + " }", box)
    return box.__out
}
let failed = 0, n = 0
const ok = (name, cond, got) => { n++; if (!cond) { failed++; console.log("FAIL " + name + (got === undefined ? "" : " " + JSON.stringify(got))) } }

const FR = lib("services/frame/FrameRoom.js", ["WINDOW_GAP", "PANEL_GAP", "RADIUS", "rect", "hits", "homes", "solve", "same", "resting", "drawnRect", "journey", "step", "bays", "nearestFree", "dock", "EDGES"])
const WM = lib("services/widgets/WidgetLayoutMath.js", ["specFor", "CATALOG", "stylesFor", "suggestedSizeFor"])
const FS = lib("services/widgets/FrameShapes.js", ["shapes", "rank", "SLIM"], { WM })
const G = lib("components/Geometry.js", ["cutoutBays", "cutoutPath"])

const o = [16, 40, 1904, 1064], M = 34
const widget = (id, type, x, y, w, h, style = "") => ({ id, type, x, y, w, h, style })
const item = (w, agents) => ({ id: w.id, rect: { x: w.x, y: w.y, w: w.w, h: w.h }, shapes: FS.shapes(w, o[2] - o[0], o[3] - o[1], M, agents) })
const crew = { rows: 6, helpers: 2 }
const desk = [widget("a", "herdr", 640, 760, 640, 300, "heart"), widget("b", "telemetry", 30, 80, 280, 190), widget("c", "clock", 1500, 80, 368, 208, "editorial"),
    widget("d", "week", 1200, 500, 704, 304, "days"), widget("e", "media", 30, 400, 300, 170), widget("f", "calendar", 30, 700, 280, 240)]
const items = desk.map(w => item(w, crew))

// every kind of widget there is
for (const type of Object.keys(WM.CATALOG)) for (const style of WM.stylesFor(type).concat([""])) {
    const size = WM.suggestedSizeFor(type, style), l = FS.shapes(widget("x", type, 0, 0, size.w, size.h, style), 1888, 1024, M, crew)
    ok(type + " " + style + " has shapes, each with an edge", l.length > 0 && l.every(s => s.w > 0 && s.h > 0 && s.edges.length > 0), l)
    ok(type + " " + style + " keeps its own size first", type === "herdr" && style === "heart" || l[0].w === size.w && l[0].h === size.h && l[0].style === style, l[0])
    ok(type + " " + style + " only takes layouts it has", l.every(s => s.style === style || WM.stylesFor(type).includes(s.style)))
}
ok("a full width widget is cut to the frame", FS.shapes(widget("x", "visualizer", 0, 0, 5000, 160, "bars"), 1888, 1024, M, crew)[0].w === 1888 - M * 2)
ok("agents come first when room is short", FS.rank("herdr") < FS.rank("clock") && FS.rank("clock") < FS.rank("wiki"))
ok("the monitor grows with the agents, and shows one line last", (l => l.length === 3 && l[0].h > l[2].h && l[2].h === 48)(FS.shapes(desk[0], 1888, 1024, M, crew)))
ok("no agents: one line", FS.shapes(desk[0], 1888, 1024, M, { rows: 0, helpers: 0 }).length === 1)

// a random desktop: nothing ever overlaps, leaves the frame or comes too near a window
let seed = 5
const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647
let was = {}, moved = 0
for (let i = 0; i < 300; i++) {
    const wins = Array.from({ length: Math.floor(rnd() * 4) }, () => ({ x: rnd() * 1500, y: 60 + rnd() * 700, w: 200 + rnd() * 1000, h: 150 + rnd() * 600 }))
    const bars = [{ x: 820, y: 40, w: 280, h: 18 }], now = FR.solve(o, items, wins, bars, was, M)
    const up = Object.values(now).filter(s => !s.folded), rects = up.map(s => FR.rect(o, s))
    let good = Object.keys(now).length === items.length
    rects.forEach((r, k) => {
        good &&= r.x >= o[0] - 1 && r.y >= o[1] - 1 && r.x + r.w <= o[2] + 1 && r.y + r.h <= o[3] + 1
        good &&= !wins.some(w => FR.hits(r, w, FR.WINDOW_GAP - 1)) && !bars.some(b => FR.hits(r, b, FR.PANEL_GAP - 1)) && !rects.some((q, j) => j !== k && FR.hits(r, q, FR.PANEL_GAP - 1))
    })
    if (!good) { ok("desktop " + i + " is clear", false, now); break }
    const again = FR.solve(o, items, wins, bars, now, M)
    if (!Object.keys(now).every(id => FR.same(now[id], again[id]))) { ok("desktop " + i + " stays as it is when nothing changes", false, [now, again]); break }
    if (Object.keys(now).some(id => !FR.same(now[id], was[id]))) moved++
    was = now
}
ok("300 desktops checked", moved > 100, moved)

const home = FR.solve(o, items, [], [], {}, M)
ok("with no window everything is at home", Object.values(home).every(s => s.home && !s.folded), home)
ok("each on the edge nearest to where it was put", home.b.edge === "left" && home.c.edge !== "left" && home.f.edge === "left" && home.a.edge === "bottom", home)
ok("neighbours keep their order", home.b.at < home.e.at && home.e.at < home.f.at)
const away = FR.solve(o, items, [{ x: 40, y: 60, w: 700, h: 500 }], [], home, M)
ok("a window sends away only what it covers", FR.same(away.c, home.c) && !FR.same(away.b, home.b), away)
ok("and they come back", Object.values(FR.solve(o, items, [], [], away, M)).every((s, i) => FR.same(s, home[items[i].id])))
const full = [{ x: 24, y: 48, w: 1872, h: 1008 }]
ok("a full screen of windows folds all of them", Object.values(FR.solve(o, items, full, [], home, M)).every(s => s.folded))
const slit = FR.solve(o, items, [{ x: 24, y: 48, w: 1872, h: 930 }], [], home, M)
ok("in a last slit the agents get the room", !slit.a.folded && slit.a.h === 48, slit)
ok("wide things do not hang from the sides", FS.shapes(desk[3], 1888, 1024, M, crew).filter(s => s.w > 700).every(s => !s.edges.includes("left")))

// dragged to an edge
const shapesOf = w => e => FS.shapes({ ...w, edge: e }, o[2] - o[0], o[3] - o[1], M, crew)
const drop = (w, x, y, blocks = [], held = "") => FR.dock(o, { x, y, w: w.w, h: w.h }, shapesOf(w), blocks, M, held)
for (const w of desk) for (const [e, x, y] of [["left", 14, 420], ["right", 1910 - w.w, 420], ["top", 700, 38], ["bottom", 700, 1070 - w.h]]) {
    const s = drop(w, x, y)
    ok(w.type + " connects to the " + e, s && s.edge === e, s)
    const at = FR.homes(o, [{ ...item({ ...w, edge: e }, crew), edge: e, rect: { x, y, w: w.w, h: w.h } }], [], M)[w.id]
    ok(w.type + " hangs there afterwards, " + e, FR.same(at, s), [at, s])
}
ok("beside the edge it stays on the desktop", drop(desk[1], 28, 420) === null && drop(desk[1], 700, 420) === null)
ok("it lets go a little later than it takes hold", drop(desk[1], 38, 420, [], "left")?.edge === "left" && drop(desk[1], 60, 420, [], "left") === null)
ok("in a corner the edge it is pushed against more", drop(desk[1], 0, 38).edge === "left" && drop(desk[1], 14, 10).edge === "top")
ok("next to something it stands beside it, never on it", (s => s && !FR.hits(FR.rect(o, s), FR.rect(o, home.b), FR.PANEL_GAP - 1))(drop(desk[2], 12, 200, [{ r: FR.rect(o, home.b), gap: FR.PANEL_GAP }])))
ok("not on an edge a bar takes up", drop(desk[1], 14, 420, [{ r: { x: 0, y: 0, w: 60, h: 1080 }, gap: FR.PANEL_GAP }]) === null)
const wall = [{ r: { x: 576, y: 496, w: 280, h: 190 }, gap: FR.PANEL_GAP }], kept = FR.homes(o, [{ ...item({ ...desk[0], edge: "left" }, crew), edge: "left", rect: { x: 16, y: 680, w: 640, h: 300 } }], wall, M).a
ok("it stays at its edge when something is put in its way", kept.edge === "left" && !kept.folded && !FR.hits(FR.rect(o, kept), wall[0].r, FR.PANEL_GAP - 1), kept)

// the visualiser goes on any side: along the top and bottom, upright at the left and right
const vis = widget("v", "visualizer", 700, 500, 352, 160, "bars"), across = widget("v", "visualizer", 24, 880, 1872, 160, "horizon")
for (const [e, x, y] of [["left", 14, 420], ["right", 1910 - 352, 420], ["top", 700, 38], ["bottom", 700, 1070 - 160]]) {
    const s = drop(vis, x, y), up = e === "left" || e === "right"
    ok("the visualiser connects to the " + e, s && s.edge === e && s.w === (up ? 160 : 352) && s.h === (up ? 352 : 160), s)
}
const wide = (px, py, held) => FR.dock(o, { x: px - 900, y: py - 80, w: 1872, h: 160, px, py }, shapesOf(across), [], M, held)
ok("one as wide as the screen follows the pointer", wide(30, 500)?.edge === "left" && wide(1890, 900)?.edge === "right" && wide(900, 1000)?.edge === "bottom" && wide(900, 500) === null)
ok("and is as tall as the screen there", wide(30, 500).h === o[3] - o[1] - M * 2 && wide(30, 500).w === 160)
ok("it gets shorter beside something else", (s => s?.edge === "left" && s.h < 900 && !FR.hits(FR.rect(o, s), FR.rect(o, home.b), FR.PANEL_GAP - 1))(FR.dock(o, { x: -800, y: 700, w: 1872, h: 160, px: 30, py: 780 }, shapesOf(across), [{ r: FR.rect(o, home.b), gap: FR.PANEL_GAP }], M, "")))
ok("put near a side it lives upright there", (s => s.edge === "left" && s.w === 160)(FR.homes(o, [item({ ...vis, x: 40, y: 500 })], [], M).v))
ok("its words are never turned", /readonly property bool bare: turns/.test(src("modules/widgets/VisualizerWidget.qml")) && !/Text \{/.test(src("modules/widgets/VisualizerWidget.qml").split("id: stage")[1]))

// travelling
const run = (from, to, others = [], clear = true) => { let t = FR.journey(o, FR.resting(from), to, others), d, k = 0, seen = [], kind = t.kind; while (t && k++ < 400) { const r = FR.step(t, 0.016, clear); t = r.trip; d = r.drawn; seen.push(d) } return { d, k, seen, kind } }
const A = { edge: "left", at: 200, w: 280, h: 190, style: "", shape: 0 }, B = { ...A, at: 700 }, C = { ...A, edge: "bottom", at: 700 }
ok("along one edge it slides", (r => r.kind === "slide" && r.k < 45 && r.d.at === 700 && r.d.deep === 280 && r.seen.every(d => d.deep > 200))(run(A, B)))
ok("not through something else", run(A, B, [{ x: 16, y: 400, w: 100, h: 60 }]).kind === "turn")
ok("to another edge it goes in and comes out", (r => r.kind === "turn" && r.seen.some(d => d.deep < 40) && r.d.edge === "bottom" && r.d.ink === 1)(run(A, C)))
ok("it waits inside the frame until its place is clear", (r => r.k > 390 && r.d.deep === 0)(run(A, C, [], false)))
ok("folding ends inside the frame", (r => r.d.deep === 0 && r.d.ink === 0 && r.k < 30)(run(A, { ...C, folded: true })))
ok("a new shape changes behind faded words", run(A, { ...B, w: 220, style: "x" }).seen.every((d, i, l) => i === 0 || d.spot === l[i - 1].spot || d.ink < 0.2))

// what the frame draws
const hung = FR.bays([FR.resting(A), FR.resting(C), FR.resting({ ...A, at: 260 })])
ok("two that touch in passing stay apart", hung.left.length === 2 && hung.left[0].x1 < hung.left[1].x0, hung.left)
const opts = { radius: 10, chamfer: 0, barX: 0, barW: 0, topTabs: [{ x0: 900, x1: 1100, depth: 30, slope: 8, radius: 0 }], panels: FR.bays([FR.resting(C), FR.resting({ ...A, edge: "top", at: 950 })]) }
const cut = G.cutoutBays(...o, opts)
ok("the frame gets them as deep as they are", cut.bot.length === 1 && cut.bot[0].depth === 190 && cut.bot[0].panel && cut.bot[0].radius === FR.RADIUS, cut.bot)
ok("never across a bar's tab", cut.top.length === 1 && !cut.top[0].panel, cut.top)
ok("without them the outline is the old one", G.cutoutPath(...o, { ...opts, panels: null }) === G.cutoutPath(...o, { ...opts, panels: undefined }) && G.cutoutPath(...o, opts) !== G.cutoutPath(...o, { ...opts, panels: null }))

// wiring
const panels = src("modules/widgets/frame/FramePanels.qml"), bezel = src("modules/ScreenBezelLayer.qml"), service = src("services/WidgetLayoutService.qml"), field = src("components/shaders/frame-music-swell.frag")
ok("on the desktop unless chosen, and always without a frame", /frameThere && Boolean\(w\) && w\.place === "frame"/.test(service) && !/\bplace\b/.test(src("services/widgets/WidgetLayoutMath.js").match(/function addWidget[\s\S]*?\n}/)[0]))
ok("each widget is drawn once", /editing \? FrameDock\.shown\(outputName\) : WidgetLayoutService\.deskWidgets\(outputName\)/.test(src("modules/widgets/DesktopWidgetsLayer.qml")) && /frameWidgets\(outputName\)/.test(panels) && /on: !WidgetLayoutService\.editMode/.test(panels))
const nudge = new Function("seat", "return function " + src("services/FrameDock.qml").match(/function (nudge[\s\S]*?\n    })/)[1])(() => ({ edge: "left" }))
const one = { id: "b", x: 16, y: 400 }
ok("the arrow keys move it along its edge, or off it", nudge("A", one, 0, 16).edge === "left" && nudge("A", one, 0, 16).y === 416 && nudge("A", one, 16, 0).place === "desktop" && Object.keys(nudge("A", one, -16, 0)).length === 0)
ok("they are drawn in the plate's own window", /sourceComponent: FramePanels/.test(bezel) && /panels\.item\?\.regions/.test(bezel))
ok("nothing ticks at rest", /running: Object\.keys\(root\.trips\)\.length > 0/.test(panels))
ok("windows are only read for widgets in the frame", /service: WindowRoom; active: root\.on && root\.widgets\.length > 0/.test(panels) && /watchers > 0/.test(src("services/FrameSense.qml")))
ok("the moving frame draws all eight of them", [0, 1, 2, 3, 4, 5, 6, 7].every(i => field.includes(`hang(u.panel${i}, p, q, t2, r2, b2, l2)`)) && /panelUniforms\(swell\.panels, 8\)/.test(src("components/FrameSwellField.qml")))

console.log(failed ? "frame-room-check: " + failed + " of " + n + " failed" : "PASS frame-room-check: " + n + " cases")
process.exit(failed ? 1 : 0)
