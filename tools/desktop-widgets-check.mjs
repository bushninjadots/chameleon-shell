#!/usr/bin/env node
// desktop-widgets-check — tests WidgetLayoutMath.js and desktop widget QML ceilings/hygiene.
import assert from "node:assert/strict"
import { existsSync, readFileSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const stripQs = s => s.replace(/^\.(pragma|import)\s+.*$/gm, "")
let pass = 0
function ok(name, cond, detail) { assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : "")); pass++ }

const WM = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "services/widgets/WidgetLayoutMath.js"), "utf8"))
    + "\n;Object.assign(WM, { GRID, CATALOG, PRESETS, CLOCK_STYLES, VIS_STYLES, GH_STYLES, SYS_ACT_STYLES, GIT_STYLES, WEATHER_STYLES, restyled, stylesFor, suggestedSizeFor, TONES, FILLS, suggestedSizeForClock, suggestedSizeForVis, specFor, snap, clampRect, snapToSiblings, freeSpot, duplicateWidget, raiseWidget, resizeRect, placePanel, dockAtTop, addWidget, updateWidget, removeWidget, applyPreset })",
    { WM, Math, String, Number, Array, Object, Date, NaN, isFinite }
)

ok("snap aligns to 16px grid", WM.snap(23) === 16 && WM.snap(25) === 32)
const bounds = { x: 20, y: 40, w: 1000, h: 600 }
const cl = WM.clampRect({ x: 0, y: 0, w: 50, h: 50 }, bounds, WM.specFor("clock"))
ok("clampRect enforces bounds and minW/minH", cl.x === 20 && cl.y === 40 && cl.w === 130 && cl.h === 80)

for (const st of WM.CLOCK_STYLES) {
    const sz = WM.suggestedSizeForClock(st)
    ok("suggestedSizeForClock(" + st + ") has positive w/h", sz.w >= 130 && sz.h >= 80)
}
ok("VIS_STYLES keeps the 10 original visualiser styles first", Array.isArray(WM.VIS_STYLES) && WM.VIS_STYLES.slice(0, 10).join() === "radial,horizon,strands,waves,bars,mirror,led,spikes,dots,scope")
for (const st of WM.VIS_STYLES) {
    const sz = WM.suggestedSizeForVis(st)
    ok("suggestedSizeForVis(" + st + ") has positive w/h", sz.w >= 192 && sz.h >= 112)
}
ok("TONES & FILLS cover prism + tinted + frameless", WM.TONES.includes("prism") && WM.FILLS.includes("tinted") && WM.FILLS.includes("frameless"))

const sn = WM.snapToSiblings({ id: "b", x: 104, y: 49, w: 200, h: 100 }, [{ id: "a", x: 100, y: 50, w: 200, h: 100 }], 10)
ok("snapToSiblings aligns x/y edges within threshold", sn.x === 100 && sn.y === 50 && sn.guideX === 100 && sn.guideY === 50)

let list = WM.addWidget([], "clock", bounds, "w1")
list = WM.addWidget(list, "notes", bounds, "w2")
ok("addWidget creates non-overlapping entries", list.length === 2 && list[0].id === "w1" && list[1].x !== list[0].x)
ok("herdr widget registered in CATALOG", WM.CATALOG.herdr && WM.CATALOG.herdr.label === "Agents")
ok("visualizer widget registered in CATALOG", WM.CATALOG.visualizer && WM.CATALOG.visualizer.label === "Visualiser")
for (const [type, label, styles, names, w, h] of [
    ["github", "GitHub", WM.GH_STYLES, "heatmap,skyline,compact", 416, 176],
    ["sysactivity", "Activity", WM.SYS_ACT_STYLES, "heatmap,coding,rhythm", 416, 176],
    ["gitinfo", "Git Info", WM.GIT_STYLES, "focus,radar", 336, 208]
]) {
    const spec = WM.CATALOG[type]
    ok(type + " catalog", spec.label === label && spec.w === w && spec.h === h && spec.card === "")
    ok(type + " styles", WM.stylesFor(type) === styles && styles.slice(0, names.split(",").length).join() === names)   // saved ids first, new layouts appended
    const item = WM.addWidget([], type, bounds)[0]
    ok(type + " defaults", item.style === styles[0] && item.w === w && item.h === h)
    for (const style of styles) {
        const size = WM.suggestedSizeFor(type, style)
        const round = style === "circular" || style === "radial"
        ok(type + " " + style, size.w === (style === "compact" ? 288 : style === "rhythm" ? 384 : round ? 256 : w)
            && size.h === (style === "compact" ? 144 : round ? 256 : h))
    }
}
ok("style dispatch", WM.stylesFor("clock") === WM.CLOCK_STYLES && WM.stylesFor("visualizer") === WM.VIS_STYLES && WM.stylesFor("weather") === WM.WEATHER_STYLES
    && WM.stylesFor("notes")[0] === "list" && WM.stylesFor("telemetry")[0] === "arc" && WM.stylesFor("media")[0] === "orb"
    && !WM.stylesFor("calendar").length && !WM.stylesFor("workspaces").length)
ok("agents: the list as before, or heartbeats", WM.stylesFor("herdr").join() === "list,heart" && WM.addWidget([], "herdr", { x: 0, y: 0, w: 1920, h: 1080 }, "h")[0].style === "")
const wSpec = WM.CATALOG.weather
const wDef = WM.addWidget([], "weather", bounds)[0]
ok("weather catalog & styles", wSpec.label === "Weather" && wDef.style === "forecast" && wDef.w === 368 && wDef.h === 176
    && WM.suggestedSizeFor("weather", "compact").w === 256 && WM.suggestedSizeFor("weather", "compact").h === 128)
{
    const add = style => WM.addWidget([], "lyrics", { x: 24, y: 56, w: 1872, h: 980 }, "l", style ? { style } : undefined)[0]
    const s = add(), l = add("line")
    ok("lyrics start as a song sheet, words straight on the wallpaper", s.style === "sheet" && s.w === 560 && s.h === 432 && s.fill === "frameless" && WM.stylesFor("lyrics").join() === "sheet,line,poster")
    const face = readFileSync(new URL("../modules/widgets/LyricsWidget.qml", import.meta.url), "utf8")
    ok("lyrics on a wallpaper: a soft shade under light words; the hard outline only where the shade can't be drawn", /TextShade \{ target: words;/.test(face) && /shaded: gpu && isFrameless/.test(face) && /contour: mixed && !shaded/.test(face))
    ok("one line of lyrics starts at the bottom centre", Math.abs(l.x + l.w / 2 - 960) <= 16 && l.y > 700, l)
    ok("another lyrics layout brings its own size, a chosen size stays", WM.restyled(s, "poster").w === 640 && WM.restyled({ ...s, w: 600 }, "poster").w === undefined && WM.restyled({ type: "clock", w: 256, h: 116, style: "orb" }, "split").w === undefined)
}
{
    const add = style => WM.addWidget([], "games", { x: 24, y: 56, w: 1872, h: 980 }, "g", style ? { style } : undefined)[0]
    const c = add(), s = add("strip")
    ok("continue playing starts as a cover, straight on the wallpaper", c.style === "cover" && c.w === 640 && c.h === 288 && c.fill === "frameless" && WM.stylesFor("games").join() === "cover,picture,strip")
    ok("its strip starts at the bottom centre", Math.abs(s.x + s.w / 2 - 960) <= 16 && s.y > 700, s)
    ok("another layout brings its own size, a chosen size stays", WM.restyled(c, "picture").h === 352 && WM.restyled({ ...c, w: 600 }, "strip").w === undefined)
}
{
    const add = style => WM.addWidget([], "week", { x: 24, y: 56, w: 1872, h: 980 }, "k", style ? { style } : undefined)[0]
    const d = add(), s = add("strip")
    ok("your week starts with its days, straight on the wallpaper", d.style === "days" && d.w === 704 && d.h === 304 && d.fill === "frameless" && WM.stylesFor("week").join() === "days,cover,strip")
    ok("its strip starts at the bottom centre, a chosen size stays", Math.abs(s.x + s.w / 2 - 960) <= 16 && s.y > 700 && WM.restyled(d, "cover").w === 608 && WM.restyled({ ...d, w: 720 }, "cover").w === undefined, s)
}
{
    const add = (type, style) => WM.addWidget([], type, { x: 24, y: 56, w: 1872, h: 980 }, "k", style ? { style } : undefined)[0]
    const s = add("songs"), low = add("songs", "strip"), w = add("wiki")
    ok("your songs starts with the most played ones on the wallpaper, its strip at the bottom centre", s.style === "top" && s.fill === "frameless" && low.h === 112 && Math.abs(low.x + low.w / 2 - 960) <= 16 && low.y > 700, [s, low])
    ok("the artist wiki starts as a page on a panel, each layout with its own size", w.style === "page" && w.fill === "tinted" && WM.restyled(w, "short").h === 224 && WM.restyled({ ...w, w: 600 }, "short").h === undefined, w)
}
const coding = WM.applyPreset("coding", { x: 24, y: 56, w: 1872, h: 1000 })
ok("coding preset lineup", coding.map(w => w.type).join() === "clock,github,sysactivity,gitinfo,herdr,notes")
ok("coding styles", coding.slice(0, 4).map(w => w.style).join() === "split,heatmap,heatmap,focus")
ok("coding widgets do not overlap at 1920x1080", coding.every((a, i) => coding.slice(i + 1).every(b =>
    a.x + a.w <= b.x || b.x + b.w <= a.x || a.y + a.h <= b.y || b.y + b.h <= a.y)))
for (const pid of WM.PRESETS) {
    const p = WM.applyPreset(pid, bounds)
    ok(`applyPreset(${pid}) produces clamped widgets`, Array.isArray(p) && p.length > 0 && p.every(w => w.x >= bounds.x && w.y >= bounds.y && w.x + w.w <= bounds.x + bounds.w && w.y + w.h <= bounds.y + bounds.h))
}
ok("applyPreset rejects unknown preset", WM.applyPreset("nope", bounds) === null)
list = WM.updateWidget(list, "w1", { x: 200, w: 300, fill: "solid" }, bounds)
ok("updateWidget updates clamped rect and fill", list[0].x === 200 && list[0].w === 300 && list[0].fill === "solid")
list = WM.removeWidget(list, "w1")
ok("removeWidget filters by id", list.length === 1 && list[0].id === "w2")

// the editor's own geometry
const area = { x: 24, y: 56, w: 1872, h: 980 }
const apart = (a, b) => a.x + a.w <= b.x || b.x + b.w <= a.x || a.y + a.h <= b.y || b.y + b.h <= a.y
let many = []
for (const t of ["clock", "notes", "media", "telemetry", "weather", "github", "calendar", "workspaces", "gitinfo", "herdr"]) many = WM.addWidget(many, t, area, t)
ok("ten added widgets never overlap", many.every((a, i) => many.slice(i + 1).every(b => apart(a, b))))
ok("a full display still takes a widget", WM.addWidget([{ id: "x", x: 20, y: 40, w: 1000, h: 600 }], "clock", bounds, "y").length === 2 && WM.freeSpot([{ x: 20, y: 40, w: 1000, h: 600 }], 130, 80, bounds) === null)
const dup = WM.duplicateWidget([{ ...many[0], visual: "led", opacity: 0.4 }], "clock", area, "copy")
ok("duplicate keeps every option, new id, free spot", dup.length === 2 && dup[1].id === "copy" && dup[1].visual === "led" && dup[1].opacity === 0.4 && apart(dup[0], dup[1]))
ok("duplicate of an unknown id changes nothing", WM.duplicateWidget(many, "nope", area).length === many.length)
ok("raise puts the widget last, once", (r => r.length === many.length && r[r.length - 1].id === "clock")(WM.raiseWidget(many, "clock")))
const box = { x: 400, y: 300, w: 256, h: 128 }, clk = WM.specFor("clock")
const left = WM.resizeRect(box, -1, 0, -50, 99, area, clk)
ok("left handle moves the left edge only", left.x + left.w === 656 && left.x === 352 && left.y === 300 && left.h === 128, left)
const tl = WM.resizeRect(box, -1, -1, 5000, 5000, area, clk)
ok("shrinking past the minimum keeps the far corner", tl.w === clk.minW && tl.h === clk.minH && tl.x + tl.w === 656 && tl.y + tl.h === 428, tl)
const br = WM.resizeRect(box, 1, 1, 9000, 9000, area, clk)
ok("growing stops at the maximum, not past the display", br.x === 400 && br.w === clk.maxW && br.y + br.h <= area.y + area.h, br)
ok("step 1 turns the grid off", WM.resizeRect(box, 1, 0, 3, 0, area, clk, 1).w === 259)
const mid = WM.snapToSiblings({ id: "a", x: 836, y: 60, w: 256, h: 128 }, [], 10, area)
ok("snaps to the display's centre line and edge", mid.x === 832 && mid.guideX === 960 && mid.y === 56 && mid.guideY === 56, mid)
ok("without bounds only the grid", WM.snapToSiblings({ id: "a", x: 836, y: 60, w: 256, h: 128 }, [], 10).x === 832)
for (const r of [{ x: 32, y: 64, w: 288, h: 176 }, { x: 1600, y: 304, w: 288, h: 192 }, { x: 752, y: 816, w: 416, h: 176 }, { x: 24, y: 700, w: 1872, h: 160 }]) {
    const p = WM.placePanel(r, 320, 340, area, null), q = { x: p.x, y: p.y, w: 320, h: 340 }
    ok("panel sits beside the widget, on the display", apart(q, r) && q.x >= area.x && q.y >= area.y && q.x + q.w <= area.x + area.w && q.y + q.h <= area.y + area.h, p)
}
ok("the dock steps to the top for a widget under it", WM.dockAtTop([{ id: "v", x: 752, y: 816, w: 416, h: 176 }], "", 640, 180, area) && !WM.dockAtTop([], "", 640, 180, area))

for (const [rel, max] of [
    ["services/EditHistory.qml", 350],
    ["modules/widgets/WidgetEditOverlay.qml", 350],
    ["modules/widgets/WidgetEditCanvas.qml", 350],
    ["modules/widgets/WidgetEditDock.qml", 350],
    ["modules/widgets/WidgetInspector.qml", 350],
    ["modules/widgets/WidgetResizeHandle.qml", 350],
    ["modules/editor/EditDock.qml", 350],
    ["modules/editor/EditDropZones.qml", 350],
    ["modules/editor/ModuleTray.qml", 350],
    ["services/WidgetLayoutService.qml", 350],
    ["modules/widgets/WidgetFrame.qml", 350],
    ["modules/widgets/DesktopWidgetsLayer.qml", 350],
    ["modules/widgets/ClockOrbWidget.qml", 350],
    ["modules/widgets/MediaOrbWidget.qml", 350],
    ["modules/widgets/NotesWidget.qml", 350],
    ["modules/widgets/LyricsWidget.qml", 350],
    ["modules/widgets/lyrics/LyricsSheet.qml", 350],
    ["modules/widgets/lyrics/LyricsBig.qml", 350],
    ["modules/widgets/lyrics/LyricsInk.qml", 350],
    ["modules/widgets/lyrics/LyricsCloud.qml", 350],
    ["modules/widgets/GamesWidget.qml", 350],
    ["modules/widgets/WeekWidget.qml", 350],
    ["modules/widgets/SongsWidget.qml", 350],
    ["modules/widgets/WikiWidget.qml", 350],
    ["modules/widgets/music/InkPicture.qml", 350],
    ["modules/widgets/music/WikiRecord.qml", 350],
    ["modules/widgets/games/GamesTile.qml", 350],
    ["modules/widgets/games/GamesInk.qml", 350],
    ["modules/widgets/HerdrWidget.qml", 350],
    ["modules/widgets/clocks/ClockOrbFace.qml", 350],
    ["modules/widgets/clocks/ClockEditorialFace.qml", 350],
    ["modules/widgets/clocks/ClockAnalogFace.qml", 350],
    ["modules/widgets/clocks/ClockSplitFace.qml", 350],
    ["modules/widgets/clocks/ClockDotMatrixFace.qml", 350],
    ["modules/widgets/clocks/ClockVerticalFace.qml", 350],
    ["modules/widgets/GitHubActivityWidget.qml", 350],
    ["modules/widgets/SystemActivityWidget.qml", 350],
    ["modules/widgets/GitInfoWidget.qml", 350],
    ["modules/widgets/WeatherWidget.qml", 350],
    ["modules/widgets/VisualizerWidget.qml", 350],
    ["modules/widgets/vis/VisRadialFace.qml", 350],
    ["modules/widgets/vis/VisHorizonFace.qml", 350]
]) {
    const src = readFileSync(join(root, rel), "utf8")
    ok(`${rel} <= ${max} lines`, src.split("\n").length <= max, src.split("\n").length)
    ok(`${rel} zero hex & literal font sizes`, !/#[0-9A-Fa-f]{3,8}\b/.test(src) && !/font\.pixelSize\s*:\s*\d/.test(src))
}

// WidgetLayoutService: an edit on a smaller display keeps the other widgets where they were saved
{
    const src = readFileSync(join(root, "services/WidgetLayoutService.qml"), "utf8")
    const fns = ["_defaultBounds", "widgetsFor", "savedWidgets", "fitVisible", "_append", "add", "remove", "duplicate"]
        .map(n => src.match(new RegExp("^    function " + n + "\\([\\s\\S]*?^    }$", "m"))?.[0] ?? "").join("\n")
    const far = { id: "far", type: "clock", style: "editorial", x: 3000, y: 1500, w: 400, h: 200 }
    const near = { ...far, id: "near", x: 24, y: 56 }
    const b = { x: 24, y: 56, w: 1872, h: 1000 }
    const run = call => new Function("WM", "Quickshell", "saved", "b", `
        let selectedId = "", out = null
        const codingProfileActive = false, codingByOutput = {}, allByOutput = { A: saved }
        const _joined = (made, list) => list.every(w => w.place === "frame") ? made.map(w => ({ place: "frame", ...w })) : made
        const isSelected = () => false, select = (o, id) => { selectedId = id }, _write = (o, l) => { out = l }
        ${fns}
        ${call}
        return { out, selectedId }`)(WM, { screens: [{ name: "A", width: 1920, height: 1080 }] }, [far, near], b)
    const kept = r => { const w = r.out.find(x => x.id === "far"); return w && w.x === 3000 && w.y === 1500 }
    const inside = w => w.x >= b.x && w.y >= b.y && w.x + w.w <= b.x + b.w && w.y + w.h <= b.y + b.h
    for (const [name, call, n] of [["duplicate", 'duplicate("A", "far", b)', 3], ["add", 'add("A", "weather", b)', 3], ["remove", 'remove("A", "near")', 1]]) {
        const r = run(call)
        ok(`${name} keeps saved positions`, r.out.length === n && kept(r), r.out)
        if (n === 3) ok(`${name} puts the new widget on the display and selects it`, inside(r.out[2]) && r.selectedId === r.out[2].id, r)
    }
}

console.log(`desktop-widgets-check: ${pass}/${pass} checks passed`)
