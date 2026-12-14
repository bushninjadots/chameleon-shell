#!/usr/bin/env node
// desktop-widgets-check — tests WidgetLayoutMath.js and desktop widget QML ceilings/hygiene.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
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
    + "\n;Object.assign(WM, { GRID, CATALOG, PRESETS, specFor, snap, clampRect, snapToSiblings, addWidget, updateWidget, removeWidget, applyPreset })",
    { WM, Math, String, Number, Array, Object, Date, NaN, isFinite }
)

ok("snap aligns to 16px grid", WM.snap(23) === 16 && WM.snap(25) === 32)
const bounds = { x: 20, y: 40, w: 1000, h: 600 }
const cl = WM.clampRect({ x: 0, y: 0, w: 50, h: 50 }, bounds, WM.specFor("clock"))
ok("clampRect enforces bounds and minW/minH", cl.x === 20 && cl.y === 40 && cl.w === 160 && cl.h === 80)

const sn = WM.snapToSiblings({ id: "b", x: 104, y: 49, w: 200, h: 100 }, [{ id: "a", x: 100, y: 50, w: 200, h: 100 }], 10)
ok("snapToSiblings aligns x/y edges within threshold", sn.x === 100 && sn.y === 50 && sn.guideX === 100 && sn.guideY === 50)

let list = WM.addWidget([], "clock", bounds, "w1")
list = WM.addWidget(list, "notes", bounds, "w2")
ok("addWidget creates non-overlapping entries", list.length === 2 && list[0].id === "w1" && list[1].x !== list[0].x)
ok("herdr widget registered in CATALOG", WM.CATALOG.herdr && WM.CATALOG.herdr.label === "Agents")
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
    ["modules/widgets/HerdrWidget.qml", 350]
]) {
    const src = readFileSync(join(root, rel), "utf8")
    ok(`${rel} <= ${max} lines`, src.split("\n").length <= max, src.split("\n").length)
    ok(`${rel} zero hex & literal font sizes`, !/#[0-9A-Fa-f]{3,8}\b/.test(src) && !/font\.pixelSize\s*:\s*\d/.test(src))
}

console.log(`desktop-widgets-check: ${pass}/${pass} checks passed`)
