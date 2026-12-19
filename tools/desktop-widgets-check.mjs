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
    + "\n;Object.assign(WM, { GRID, CATALOG, PRESETS, CLOCK_STYLES, VIS_STYLES, GH_STYLES, SYS_ACT_STYLES, GIT_STYLES, WEATHER_STYLES, stylesFor, suggestedSizeFor, TONES, FILLS, suggestedSizeForClock, suggestedSizeForVis, specFor, snap, clampRect, snapToSiblings, addWidget, updateWidget, removeWidget, applyPreset })",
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
    && !WM.stylesFor("calendar").length && !WM.stylesFor("workspaces").length && !WM.stylesFor("herdr").length)
const wSpec = WM.CATALOG.weather
const wDef = WM.addWidget([], "weather", bounds)[0]
ok("weather catalog & styles", wSpec.label === "Weather" && wDef.style === "forecast" && wDef.w === 368 && wDef.h === 176
    && WM.suggestedSizeFor("weather", "compact").w === 256 && WM.suggestedSizeFor("weather", "compact").h === 128)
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

for (const [rel, max] of [
    ["services/WidgetLayoutService.qml", 350],
    ["modules/widgets/WidgetFrame.qml", 350],
    ["modules/widgets/DesktopWidgetsLayer.qml", 350],
    ["modules/widgets/ClockOrbWidget.qml", 350],
    ["modules/widgets/MediaOrbWidget.qml", 350],
    ["modules/widgets/NotesWidget.qml", 350],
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

console.log(`desktop-widgets-check: ${pass}/${pass} checks passed`)
