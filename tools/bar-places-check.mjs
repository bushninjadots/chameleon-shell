#!/usr/bin/env node
// Where bar modules sit and which style controls they get: PillStyle.js (movePlaced, styleControls, targets, common), BarGeometry.js
// (clusters, roundEnds) and LayoutEdits.js (splitAll) for the top and bottom bar, the side bars and the corners.
import { readFileSync } from "node:fs"
import { dirname, join } from "node:path"
import { fileURLToPath } from "node:url"
const root = join(dirname(fileURLToPath(import.meta.url)), "..")
const load = (f, names) => new Function(readFileSync(join(root, f), "utf8").replace(/^\.(pragma|import).*$/gm, "") + `\nreturn { ${names} }`)()
const Cat = load("modules/bar/ModuleCatalog.js", "placeNames, cornerIds, barIds, sectionsFor, moduleEdges, quickLooks, isVerticalBar, parseKey, keyOf, removeFromBay, _renameOverride")
const MS = load("services/state/ModuleStyle.js", "barModules")
const C = { ...Cat, ...new Function("C", "MS", readFileSync(join(root, "modules/bar/PillStyle.js"), "utf8").replace(/^\.(pragma|import).*$/gm, "")
    + "\nreturn { movePlaced, styleControls, targets, common, patchFor, clearPatch, MIXED }")(Cat, MS) }
const G = load("modules/bar/BarGeometry.js", "clusters, roundEnds, railWidth, frameMode")
let bad = 0
const ok = (name, cond, got) => { console.log((cond ? "ok   " : "FAIL ") + name + (cond ? "" : " " + JSON.stringify(got))); if (!cond) bad++ }
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b)

const layout = () => ({ bars: { top: { left: ["a"], center: [], right: ["b"], notches: [{ modules: ["n"] }] }, left: { top: ["c", "d"], center: [], bottom: [] } },
    corners: { tl: ["p"], tr: [], bl: [], br: [] },
    moduleOverrides: { "top.left.a": { fill: "glass" }, "left.top.c": { split: true }, "corner.tl.p": { fill: "solid" }, "top.notch0.n": { accent: "text" } } })
let L = C.movePlaced(layout(), "top.left.a", "right")
ok("top bar: moved, style follows", same(L.bars.top.left, []) && same(L.bars.top.right, ["b", "a"]) && L.moduleOverrides["top.right.a"].fill === "glass" && !L.moduleOverrides["top.left.a"], L)
L = C.movePlaced(layout(), "left.top.c", "bottom")
ok("side bar: moved, style follows", same(L.bars.left.top, ["d"]) && same(L.bars.left.bottom, ["c"]) && L.moduleOverrides["left.bottom.c"].split === true, L)
L = C.movePlaced(layout(), "corner.tl.p", "br")
ok("corner: moved, style follows", same(L.corners.tl, []) && same(L.corners.br, ["p"]) && L.moduleOverrides["corner.br.p"].fill === "solid", L)
L = C.movePlaced(layout(), "top.notch0.n", "center")
ok("out of a notch", same(L.bars.top.notches[0].modules, []) && same(L.bars.top.center, ["n"]) && L.moduleOverrides["top.center.n"].accent === "text", L)
ok("a section the bar does not have changes nothing", same(C.movePlaced(layout(), "left.top.c", "right"), layout()) && same(C.movePlaced(layout(), "corner.tl.p", "center"), layout()))

const none = () => undefined
const top = C.styleControls("top", "left", {}, none), side = C.styleControls("left", "top", {}, none)
const corner = C.styleControls("corner", "br", {}, none), bay = C.styleControls("top", "notch0", {}, none)
ok("only the top and bottom bar offer a notch edge", top.edges.some(e => e.v === "notch") && !side.edges.some(e => e.v === "notch") && side.split && side.edges.length === 3)
ok("corners and notches have no island or edge", !corner.split && !corner.edges.length && !bay.split && !bay.edges.length)
ok("their quick looks leave the island alone", corner.looks.length === 3 && corner.looks.every(q => q.patch.split === undefined && q.patch.attach === undefined))
ok("a chosen shape hides rounding", !C.styleControls("top", "left", { shapeOverride: "pill" }, none).rounding && top.rounding)
ok("cut angle needs a cut", !top.cutAngle && C.styleControls("top", "left", { shapeOverride: "chamfer" }, none).cutAngle && C.styleControls("top", "left", {}, k => k === "chamferSize" ? 6 : undefined).cutAngle)
ok("opacity and border width need a surface", !top.opacity && !top.borderWidth && C.styleControls("top", "left", { split: true }, none).opacity && C.styleControls("top", "left", { border: "accent" }, none).borderWidth && !C.styleControls("top", "left", { fill: "none" }, none).opacity)
ok("every place has a name", C.cornerIds.concat(C.sectionsFor("top"), C.sectionsFor("left")).every(s => C.placeNames[s]))

ok("a split module breaks the run", same(G.clusters(["a", "b", "c", "d"], k => k === "c").map(c => [c.split, c.keys]), [[false, ["a", "b"]], [true, ["c"]], [false, ["d"]]]))
ok("an empty section has no island", same(G.clusters(undefined, () => false), []))

L = layout()
ok("one bar, the corners, everything", same(C.targets(L, "top", "bar"), ["top.left.a", "top.right.b", "top.notch0.n"]) && same(C.targets(L, "corner", "bar"), ["corner.tl.p"]) && C.targets(L, "top", "every").length === 6, C.targets(L, "top", "every"))
ok("what they share", same(C.common({ a: { fill: "glass", border: "glow", padX: 4 }, b: { fill: "glass", padX: 8 } }, ["a", "b"]), { fill: "glass", border: C.MIXED }))
ok("a look fits each place", same(C.patchFor("corner.tl.p", { split: true, attach: "notch", fill: "solid" }), { fill: "solid" }) && C.patchFor("left.top.c", { split: true, attach: "notch" }).attach === "flush" && C.patchFor("top.left.a", { attach: "notch" }).attach === "notch")

const H = load("services/state/LayoutEdits.js", "splitAll, patchModules")
L = layout(); H.splitAll(L, "left", true)
ok("SPLIT ALL reaches a side bar", L.moduleOverrides["left.top.d"]?.split === true, L.moduleOverrides)
H.splitAll(L, "left", false)
ok("MERGE ALL too", !L.moduleOverrides["left.top.d"] && !L.moduleOverrides["left.top.c"], L.moduleOverrides)
L = layout(); H.patchModules(L, C.targets(L, "top", "every"), { fill: "tinted" }, C.patchFor)
ok("one change reaches them all", C.targets(L, "top", "every").every(k => L.moduleOverrides[k].fill === "tinted") && L.moduleOverrides["left.top.c"].split === true)
H.patchModules(L, C.targets(L, "top", "every"), C.clearPatch(), C.patchFor)
ok("and back, options kept", !L.moduleOverrides["top.left.a"], L.moduleOverrides)

ok("the frame is as wide as a side bar that is on", G.railWidth({ enabled: true, width: 44, top: ["a"] }) === 44 && G.railWidth({ enabled: false, width: 44, top: ["a"] }) === 0 && G.railWidth({ enabled: true, top: [] }) === 0
    && G.railWidth({ enabled: true, width: 10, bottom: ["a"] }) === 32)
ok("a side bar has no tabs", G.frameMode({ frameModes: { left: "tabs", top: "tabs" } }, 10, "left") === "fused" && G.frameMode({ frameModes: { left: "tabs", top: "tabs" } }, 10, "top") === "tabs")

const Geo = load("components/Geometry.js", "path, stepSpec")
ok("a step on the long sides of a bar and of a side bar", Geo.stepSpec(400, 32).vertical === false && Geo.stepSpec(38, 300).vertical === true && Geo.stepSpec(38, 300).depth === 2)
ok("no step on a small pill or down the side of a panel", Geo.stepSpec(60, 24) === null && Geo.stepSpec(400, 700).vertical === false)
const corners = (w, h, o) => (Geo.path(w, h, Object.assign({ radius: 0, stepped: true }, o)).match(/[ML]/g) || []).length
ok("no step on the side that lies on the screen edge", corners(400, 32, {}) - corners(400, 32, { docked: "top" }) === 4 && corners(38, 300, {}) - corners(38, 300, { docked: "left" }) === 4, [corners(400, 32, {}), corners(400, 32, { docked: "top" })])
ok("what a step shows is only asked for a stepped island", C.styleControls("top", "left", { split: true }, k => k === "border" ? "stepped" : undefined).step && !top.step)
process.exit(bad ? 1 : 0)
