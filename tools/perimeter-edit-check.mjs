#!/usr/bin/env node
// perimeter-edit-check — verifies vertical notch SVG generation, all 4 corner morphing modes,
// perimeter drop hit-testing, direct notch drag/resize/transfer math, ModuleCatalog perimeter moves,
// and an offscreen Quickshell load of CornerDock, PerimeterHost, EditPerimeterOverlay & NotchToolbar.
import { mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync, mkdirSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (cond, name, extra) => {
    if (cond) console.log("PASS " + name)
    else { failed++; console.log("FAIL " + name + (extra === undefined ? "" : " :: " + JSON.stringify(extra))) }
}

const geomSrc = readFileSync(join(root, "components/Geometry.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
const geom = vm.runInNewContext(geomSrc + "\n;({ path, cutoutPath, normalizeNotches, maxDepth, clamp, filleted })", { Math, Object, Number, Array })

const cornerSrc = readFileSync(join(root, "components/CornerGeometry.js"), "utf8")
    .replace(/^\.pragma library\s*$/m, "")
    .replace(/^\.import "Geometry\.js" as G\s*$/m, "")
const cornerGeo = vm.runInNewContext(cornerSrc + "\n;({ cornerMorphSpec, cornerPath })", { G: geom, Math, Object, Number, Array })

const catalogSrc = readFileSync(join(root, "modules/bar/ModuleCatalog.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
const Catalog = vm.runInNewContext(catalogSrc + "\n;({ locate, locateAnywhere, placeInBay, moveModuleAnywhere, sectionsFor, newNotch, stepModule, searchUnused })", { Math, Object, Number, Array, String })

const nsSrc = readFileSync(join(root, "modules/editor/NotchSize.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
const NS = vm.runInNewContext(nsSrc + "\n;({ clamp, safeMargin, limits, read, step })", { Math, Object, Number, Array })
const pdragSrc = readFileSync(join(root, "modules/editor/PerimeterDrag.js"), "utf8")
    .replace(/^\.pragma library\s*$/m, "")
    .replace(/^\.import ".*ModuleCatalog\.js" as Catalog\s*$/m, "")
    .replace(/^\.import ".*NotchSize\.js" as NS\s*$/m, "")
const PDrag = vm.runInNewContext(pdragSrc + "\n;({ hitTarget, notchHandleUpdate, detectNotchTransferEdge, transferPos, computeInsertIndex, notchScreenRect, collectNotchItems, notchGripPoint, notchResizeHandles, notchOutline, formatNotchHud, makeNotchDrag, handleCursorKind, buildEditMaskRects })", { Math, Object, Number, Array, String, Catalog, NS })
const neditSrc = readFileSync(join(root, "modules/editor/NotchEdit.js"), "utf8")
    .replace(/^\.pragma library\s*$/m, "").replace(/^\.import ".*ModuleCatalog\.js" as Catalog\s*$/m, "")
const NEdit = vm.runInNewContext(neditSrc + "\n;({ applyNotchEdit, addNotchToBar, deleteNotchFromBar })", { Math, Object, Number, Array, String, Catalog })

const notchFitSrc = readFileSync(join(root, "modules/bar/NotchFit.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
const NotchFit = vm.runInNewContext(notchFitSrc + "\n;({ effectiveBay })", { Math, Object, Number, Array })

// 1. Vertical notches in Geometry.js
for (const edge of ["left", "right"]) {
    for (const curve of ["", "concave"]) {
        const p = geom.path(38, 600, { notches: [{ edge, pos: 0.5, width: 220, depth: 16, slope: 18, curve }] })
        ok(/^M .* Z$/.test(p) && !/NaN/.test(p), `Geometry.path vertical notch (${edge}, ${curve || "angled"})`, p.slice(0, 90))
    }
}

// 2. CornerGeometry across all 4 corners × 6 morph modes (incl. semicircle arc) × single/L-shape
for (const corner of ["tl", "tr", "bl", "br"]) {
    for (const mode of ["chamfer", "pill", "round", "semicircle", "concave", "cut"]) {
        const single = cornerGeo.cornerPath(84, 68, { corner, mode, innerChamfer: 14, innerRadius: mode === "semicircle" ? 999 : 16, outerRadius: 8, chamferAngle: 45, lShape: false })
        ok(/^M .* Z$/.test(single) && !/NaN/.test(single), `CornerGeometry single (${corner}, ${mode})`, single.slice(0, 80))
        const lpath = cornerGeo.cornerPath(150, 120, { corner, mode, innerChamfer: 12, innerRadius: mode === "semicircle" ? 36 : 14, armX: 52, armY: 42, lShape: true })
        ok(/^M .* Z$/.test(lpath) && !/NaN/.test(lpath), `CornerGeometry L-elbow (${corner}, ${mode})`, lpath.slice(0, 80))
    }
}
const trArc = cornerGeo.cornerPath(84, 68, { corner: "tr", mode: "semicircle", innerRadius: 999, flush: false, lShape: false })
ok(/^M 84 68 C .* L 84 0 Z$/.test(trArc), "CornerGeometry tr semicircle arc follows clean clockwise contour without bow-tie", trArc)
ok(cornerGeo.cornerMorphSpec("tl", 1, { cornerStyle: { style: "semicircle", radius: 96 } }).mode === "semicircle", "cornerMorphSpec honors explicit semicircle style")
const bezelConcaveLeft = geom.cutoutPath(12, 34, 1908, 1068, {
    radius: 10, chamfer: 0, grow: 0.5, barX: 14, barW: 1892, railY: 34, railH: 1034,
    topNotches: [{ pos: 0.5, width: 260, depth: 24, slope: 20, curve: "concave" }],
    leftNotches: [{ pos: 0.5, width: 180, depth: 20, slope: 16, curve: "" }],
    rightNotches: [{ pos: 0.5, width: 180, depth: 20, slope: 16, curve: "concave" }]
})
ok(/^M .* Z$/.test(bezelConcaveLeft) && bezelConcaveLeft.includes(" C ") && !/NaN/.test(bezelConcaveLeft),
   "Geometry.cutoutPath supports concave top/side notches and miter grow offset")
ok(cornerGeo.cornerMorphSpec("tl", 3, { chamfer: 8 }).lShape === true, "cornerMorphSpec enables L-shape at >=3 modules")
ok(cornerGeo.cornerMorphSpec("tl", 2, { chamfer: 8 }).lShape === false, "cornerMorphSpec keeps gusset for 1-2 modules (no empty vertical stub)")
ok(cornerGeo.cornerMorphSpec("br", 1, { radius: 999 }).mode === "pill", "cornerMorphSpec maps 999 radius to pill")

// 3. Perimeter hitTarget & ModuleCatalog.moveModuleAnywhere
const barRects = {
    "DP-1:top": { barId: "top", edge: "top", x: 0, y: 0, w: 1920, h: 42, bodyX: 0, bodyY: 0, bodyW: 1920, bodyH: 30,
        notches: [{ edge: "bottom", pos: 0.5, width: 300, depth: 14, slope: 18 }] }
}
ok(PDrag.hitTarget(18, 18, 1920, 1080, barRects, "DP-1").id === "tl", "hitTarget hits TL corner")
ok(PDrag.hitTarget(1905, 1065, 1920, 1080, barRects, "DP-1").id === "br", "hitTarget hits BR corner")
ok(PDrag.hitTarget(960, 1068, 1920, 1080, barRects, "DP-1").barId === "bottom", "hitTarget hits bottom bar")
ok(PDrag.hitTarget(12, 540, 1920, 1080, barRects, "DP-1").barId === "left" && PDrag.hitTarget(12, 540, 1920, 1080, barRects, "DP-1").section === "center", "hitTarget hits left rail center")
ok(PDrag.hitTarget(1908, 160, 1920, 1080, barRects, "DP-1").barId === "right" && PDrag.hitTarget(1908, 160, 1920, 1080, barRects, "DP-1").section === "top", "hitTarget hits right rail top")
ok(PDrag.hitTarget(960, 540, 1920, 1080, barRects, "DP-1") === null, "hitTarget returns null in open desktop center")
ok(PDrag.hitTarget(960, 38, 1920, 1080, barRects, "DP-1").kind === "notch", "hitTarget hits reported notch bay")

let layout = {
    bars: {
        top: { enabled: true, edge: "top", shape: "notch", notches: [{ edge: "bottom", pos: 0.5, width: 300, depth: 14, slope: 18 }], left: ["workspaces"], center: ["clock"], right: ["net"] },
        bottom: { enabled: true, edge: "bottom", mode: "off", left: ["clock"], center: ["visualizer"], right: [] }
    },
    corners: { tl: [], tr: [], bl: [], br: [] },
    moduleOverrides: { "top.right.net": { accent: "nominal" } }
}
layout = Catalog.moveModuleAnywhere(layout, "net", { kind: "corner", id: "tr" })
ok(layout.corners.tr.includes("net") && layout.moduleOverrides["corner.tr.net"]?.accent === "nominal", "moveModuleAnywhere to TR corner migrates override")
layout = Catalog.moveModuleAnywhere(layout, "net", { kind: "bar", barId: "top", section: "center" })
ok(layout.bars.top.center.includes("net") && !layout.corners.tr.includes("net"), "moveModuleAnywhere moves from corner to top center")
layout = Catalog.moveModuleAnywhere(layout, "net", { kind: "bar", barId: "bottom", section: "right" })
ok(layout.bars.bottom.mode === "islands" && layout.bars.bottom.right.includes("net") && layout.bars.bottom.left.length === 0,
   "dropping on off bottom bar enables clean islands bar with dropped module")

// 3b. Keyboard reorder and the add tray's search
{
    const L = () => ({ bars: { top: { left: ["title"], center: [], right: ["net", "volume"] } }, corners: { tl: [], tr: [], bl: [], br: [] }, moduleOverrides: { "top.right.net": { accent: "nominal" } } })
    const swap = Catalog.stepModule(L(), "top", "right", "net", 1)
    ok(swap.section === "right" && swap.layout.bars.top.right.join() === "volume,net", "stepModule swaps with the neighbour", swap)
    const cross = Catalog.stepModule(L(), "top", "right", "net", -1)
    ok(cross.section === "center" && cross.layout.bars.top.center.join() === "net" && cross.layout.moduleOverrides["top.center.net"]?.accent === "nominal", "stepModule crosses sections and keeps the module's look", cross)
    ok(Catalog.stepModule(L(), "top", "left", "title", -1) === null && Catalog.stepModule(L(), "top", "notch0", "net", 1) === null, "stepModule stops at the ends and outside sections")
    ok(Catalog.searchUnused(L(), "key lay").join() === "kblayout" && !Catalog.searchUnused(L(), "").includes("net") && Catalog.searchUnused(L(), "zzz").length === 0, "searchUnused matches word starts and leaves out placed modules")
    const parked = L(); parked.bars.bottom = { mode: "off", left: [], center: ["visualizer"], right: [] }
    ok(Catalog.searchUnused(parked, "vis").join() === "visualizer", "a module parked on a bar that is off can still be added")
    ok(Catalog.searchUnused({ bars: {}, corners: {} }, "s")[0] !== "tray" && Catalog.searchUnused({ bars: {}, corners: {} }, "tray")[0] === "tray", "names that begin with the query come first")
}

// 4. Direct notch manipulation + cross-edge transfer
const snapped = PDrag.notchHandleUpdate({ pos: 0.48, width: 260, depth: 14, slope: 16 }, "body", 30, 0, 1920, "top", false)
ok(Math.abs(snapped.pos - 0.5) < 0.001 && snapped.snapped === true, "notch drag snaps cleanly to 0.5 center", snapped)
const resized = PDrag.notchHandleUpdate({ pos: 0.5, width: 260, depth: 14, slope: 16 }, "depth", 0, 12, 1920, "top", false)
ok(resized.depth === 26, "notch depth handle increases depth cleanly", resized)
ok(PDrag.detectNotchTransferEdge(960, 1070, 1920, 1080, "top") === "bottom", "detectNotchTransferEdge detects top->bottom pull")
const xfer = NEdit.applyNotchEdit(layout, "top", 0, { pos: 0.5, transferPos: 0.35, width: 220, depth: 18, slope: 16, radius: 0, curve: "concave" }, "bottom")
ok(xfer.barId === "bottom" && layout.bars.top.notches.length === 0 && layout.bars.bottom.notches[0].edge === "top" && layout.bars.bottom.notches[0].pos === 0.35,
   "applyNotchEdit transfers notch cleanly across edges with mapped pos")
ok(PDrag.detectNotchTransferEdge(960, 20, 1920, 1080, "bottom") === "top", "detectNotchTransferEdge switches bottom->top immediately at top screen edge")
ok(PDrag.detectNotchTransferEdge(16, 540, 1920, 1080, "top") === "left", "detectNotchTransferEdge switches top->left at left edge")
ok(PDrag.detectNotchTransferEdge(1904, 540, 1920, 1080, "top") === "right", "detectNotchTransferEdge switches top->right at right edge")
ok(Math.abs(PDrag.transferPos(960, 540, 1920, 1080, "top", false) - 0.5) < 0.001, "transferPos maps & snaps X along the bar")

// Wave 4: ModuleCatalog auto-depth & unified notchMotion detach
let bayLayout = {
    bars: { top: { enabled: true, edge: "top", shape: "notch", notches: [{ edge: "bottom", pos: 0.5, width: 120, depth: 12, slope: 12 }], left: ["workspaces"], center: ["clock"], right: ["net"], notchMotion: { modules: ["volume"] } } },
    corners: { tl: [], tr: [], bl: [], br: [] }
}
bayLayout = Catalog.moveModuleAnywhere(bayLayout, "net", { kind: "notch", barId: "top", bayIndex: 0 })
ok(bayLayout.bars.top.notches[0].depth >= 32 && bayLayout.bars.top.notches[0].width >= 140,
   "moveModuleAnywhere into notch bay auto-deepens bay to >= 32px")
bayLayout = Catalog.moveModuleAnywhere(bayLayout, "volume", { kind: "bar", barId: "top", section: "right" })
ok(!bayLayout.bars.top.notchMotion.modules.includes("volume") && bayLayout.bars.top.right.includes("volume"),
   "moveModuleAnywhere detaches legacy notchMotion.modules cleanly without duplicating")

// D-004: intra-section insert index calculation
const centerSlots = [{ key: "bento", mid: 920 }, { key: "clock", mid: 1000 }]
ok(PDrag.computeInsertIndex(centerSlots, "clock", 880) === 0, "computeInsertIndex places dragged clock before bento")
ok(PDrag.computeInsertIndex(centerSlots, "bento", 1040) === 1, "computeInsertIndex places dragged bento after clock")
const reordered = Catalog.moveModuleAnywhere({
    bars: { top: { enabled: true, edge: "top", left: ["workspaces"], center: ["bento", "clock"], right: ["net"] } },
    corners: { tl: [], tr: [], bl: [], br: [] }
}, "clock", { kind: "bar", barId: "top", section: "center" }, 0)
ok(reordered.bars.top.center[0] === "clock" && reordered.bars.top.center[1] === "bento", "moveModuleAnywhere preserves intra-section order")

// D-003 / D-001 helpers: collectNotchItems, notchGripPoint & formatNotchHud
const collected = PDrag.collectNotchItems(barRects, null, "DP-1")
ok(collected.length === 1 && collected[0].barId === "top", "collectNotchItems collects notches for active output", collected)
const gpTop = PDrag.notchGripPoint({ edge: "top", rect: { x: 810, y: 30, w: 300, h: 14 }, notch: { modules: [] } })
const gpBot = PDrag.notchGripPoint({ edge: "bottom", rect: { x: 810, y: 1036, w: 300, h: 14 }, notch: { modules: [] } })
const gpPopTop = PDrag.notchGripPoint({ edge: "top", vert: false, rect: { x: 810, y: 30, w: 300, h: 32 }, notch: { modules: ["volume"] } })
ok(gpTop.x === 960 && gpTop.y === 78 && gpBot.y === 1002,
   "notchGripPoint keeps the grip outside even an empty notch (the bar's centre row sits in wide notches)", { gpTop, gpBot })
const outline = PDrag.notchOutline({ edge: "top", vert: false, notch: { slope: 72 } }, 980, 14)
ok(outline.length === 4 && outline[0].y === 2 && outline[3].y === 2 && outline[1].x === 72 && outline[2].x === 908 && outline[1].y > 12,
   "notchOutline is the open trapezoid: no segment along the bar edge", outline)
ok(gpPopTop.x === 960 && gpPopTop.y === 96,
   "notchGripPoint offsets grip outside bay when bay holds modules", gpPopTop)
// three handles, live without selection: sides grab the whole slanted side, the depth bar spans the far edge
for (const edge of ["top", "bottom", "left", "right"]) {
    const vert = edge === "left" || edge === "right"
    const rect = vert ? { x: 40, y: 400, w: 30, h: 300 } : { x: 810, y: 30, w: 300, h: 30 }
    const hs = PDrag.notchResizeHandles({ vert, edge, rect, notch: { slope: 24 } })
    const inside = (p, r) => p.x >= r.x && p.y >= r.y && p.x + p.w <= r.x + r.w && p.y + p.h <= r.y + r.h
    const st = hs.find(h => h.h === "start"), en = hs.find(h => h.h === "end"), dp = hs.find(h => h.h === "depth")
    const farEdge = edge === "top" ? rect.y + rect.h : edge === "bottom" ? rect.y : edge === "left" ? rect.x + rect.w : rect.x
    const dpMid = vert ? dp.pill.x + dp.pill.w / 2 : dp.pill.y + dp.pill.h / 2
    ok(hs.length === 3 && hs.every(h => inside(h.pill, h.hit)) && Math.abs(dpMid - farEdge) <= 5
       && (vert ? st.hit.y < en.hit.y : st.hit.x < en.hit.x) && (vert ? dp.hit.h >= 40 : dp.hit.w >= 40),
       "notchResizeHandles: 3 grab zones (sides + far edge) on a " + edge + " bar", hs)
}
// a side dragged outward widens symmetrically (centre stays); inward narrows; Shift moves one side only
{
    const base = { pos: 0.5, width: 260, depth: 24, slope: 24 }
    const wOut = PDrag.notchHandleUpdate(base, "end", 30, 0, 1900, "top", false, 12)
    const wIn = PDrag.notchHandleUpdate(base, "start", 30, 0, 1900, "top", false, 12)
    const one = PDrag.notchHandleUpdate(base, "end", 30, 0, 1900, "top", true, 12)
    const deeper = PDrag.notchHandleUpdate(base, "depth", 0, 10, 1900, "top", false, 12)
    const deeperB = PDrag.notchHandleUpdate(base, "depth", 0, -10, 1900, "bottom", false, 12)
    const sideV = PDrag.notchHandleUpdate(base, "start", 0, -20, 1000, "left", false, 12)
    ok(wOut.width === 320 && wOut.pos === 0.5 && wIn.width === 200 && wIn.pos === 0.5 && one.width === 290 && one.pos !== 0.5
       && deeper.depth === 34 && deeperB.depth === 34 && sideV.width === 300,
       "side drag widens about the centre, far-edge drag deepens on every edge", { wOut, wIn, one, deeper, deeperB, sideV })
}
// chameleon-r1p7: the grip's hit box no longer overlaps the depth handle's
{
    const it = { vert: false, edge: "top", rect: { x: 810, y: 30, w: 300, h: 30 }, notch: { slope: 24, modules: [] } }
    const m = PDrag.buildEditMaskRects([it], { barId: undefined, index: 0 })
    const grip = m.grips[0], depthBox = m.hnds[2]
    ok(grip && depthBox && depthBox.y + depthBox.h <= grip.y, "grip hit box sits clear below the depth handle's", { grip, depthBox })
}
// sizing steppers (NotchSize.step): clamps, centre pulled in, slope follows width
{
    const n = { pos: 0.5, width: 260, depth: 24, slope: 24 }
    ok(JSON.stringify(NS.step(n, "width", 10, 1900, 12)) === JSON.stringify({ pos: 0.5, width: 270, depth: 24, slope: 24 }), "NotchSize.step widens about the centre")
    ok(NS.step(n, "depth", -100, 1900, 12).depth === 8 && NS.step(n, "depth", 500, 1900, 12).depth === 96, "NotchSize.step clamps depth to 8..96")
    ok(NS.step(n, "width", 5000, 1900, 12).width === Math.round(1900 * 0.88), "NotchSize.step clamps width to the bar's 88%")
    const edgeN = NS.step({ pos: 0.95, width: 260, depth: 24, slope: 24 }, "width", 200, 1900, 12)
    ok(edgeN.pos * 1900 + edgeN.width / 2 <= 1900 - 12, "NotchSize.step pulls a widened notch back inside the safe end", edgeN)
    ok(NS.step({ pos: 0.5, width: 100, depth: 24, slope: 40 }, "width", -20, 1900, 12).slope === 36, "NotchSize.step re-clamps slope to 45% of a narrower notch")
    ok(NS.step({ pos: 950, width: 260, depth: 24 }, "pos", 10, 1900, 12).pos === 0.5053, "NotchSize.step converts a px pos to a fraction")
}
// deleting a notch keeps its docked modules (they return to the centre section)
{
    const L = { bars: { top: { center: ["clock"], notches: [{ pos: 0.5, width: 260, depth: 24, modules: ["volume", "clock"] }] } } }
    const out = NEdit.deleteNotchFromBar(L, "top", 0)
    ok(out.bars.top.notches.length === 0 && JSON.stringify(out.bars.top.center) === JSON.stringify(["clock", "volume"]), "deleteNotchFromBar returns docked modules to the centre", out.bars.top)
}
{
    // overrides keyed by bay index follow their bays (chameleon-r1p7.2)
    const L = { bars: { top: { center: ["net"], notches: [{ modules: ["clock"] }, { modules: ["volume"] }, { modules: ["battery"] }] },
                        bottom: { notches: [{ modules: ["x"] }] } },
                moduleOverrides: { "top.notch0.clock": { tone: "a" }, "top.notch1.volume": { tone: "b" }, "top.notch2.battery": { tone: "c" },
                                   "top.center.net": { tone: "n" }, "bottom.notch1.x": { tone: "keep" }, "top.notch10.y": { tone: "d" } } };
    const out = NEdit.deleteNotchFromBar(L, "top", 1);
    const o = out.moduleOverrides;
    ok(o["top.notch0.clock"].tone === "a" && o["top.notch1.battery"].tone === "c" && o["top.center.volume"].tone === "b"
       && o["top.notch9.y"].tone === "d" && o["bottom.notch1.x"].tone === "keep" && o["top.center.net"].tone === "n"
       && !o["top.notch2.battery"] && !o["top.notch1.volume"] && !o["top.notch10.y"], "deleting bay 2 moves its overrides to the centre and shifts later bays", o);
    const L2 = { bars: { top: { center: ["clock"], notches: [{ modules: ["clock"] }] } }, moduleOverrides: { "top.notch0.clock": { tone: "bay" }, "top.center.clock": { tone: "centre" } } };
    const o2 = NEdit.deleteNotchFromBar(L2, "top", 0).moduleOverrides;
    ok(o2["top.center.clock"].tone === "centre" && !o2["top.notch0.clock"], "a module already in the centre keeps the centre's override", o2);
}
// a resize starts from the saved size, not the extended edit-mode preview (no bake-in on click)
{
    const saved = { pos: 0.5, width: 260, depth: 24, slope: 24, radius: 0, curve: "" }
    const it = { barId: "top", edge: "top", index: 0, barLen: 1900, vert: false, notch: saved }
    const d = PDrag.makeNotchDrag(it, "end", { x: 0, y: 0 })
    const next = PDrag.notchHandleUpdate(d.base, "end", 0, 0, d.barLen, "top", false, 12)
    const L = NEdit.applyNotchEdit({ bars: { top: { notches: [saved] } } }, "top", 0, Object.assign({}, d, next), "top").layout
    const n = L.bars.top.notches[0]
    ok(n.width === 260 && n.depth === 24 && n.slope === 24, "a zero-move resize keeps the saved size", n)
}
ok(PDrag.formatNotchHud({ barId: "top", targetEdge: "top", width: 260, depth: 22, slope: 16, pos: 0.5, snapped: true }) === "W 260 · D 22 · S 16 · 50% [SNAP]",
   "formatNotchHud formats normal snapped resize")
ok(PDrag.formatNotchHud({ barId: "top", targetEdge: "bottom" }) === "MOVE NOTCH → BOTTOM",
   "formatNotchHud formats cross-edge transfer")
ok(PDrag.buildEditMaskRects(collected, null).hnds.length === 3 && PDrag.buildEditMaskRects(collected, { barId: "top", index: 0 }).hnds.length === 3,
   "buildEditMaskRects: the 3 resize handles take input with or without a selection")
ok(PDrag.handleCursorKind("depth", false) === "v" && PDrag.handleCursorKind("start", false) === "h" && PDrag.handleCursorKind("depth", true) === "h",
   "handleCursorKind maps horizontal/vertical directional cursors")
ok(PDrag.buildEditMaskRects([{ barId: "top", edge: "top", index: 0, barLen: 1920, vert: false, notch: { pos: 0.5, width: 200, depth: 14 }, rect: { x: 860, y: 30, w: 200, h: 14 } }], null).bays.length === 1,
   "buildEditMaskRects exposes empty notch bay hit rect for direct dragging")

// Wave 2b: NotchFit.effectiveBay + per-notch behavior/trigger/events preservation
const autoHideBay = NotchFit.effectiveBay({ pos: 0.5, width: 120, depth: 14, slope: 12, behavior: "fold-in", modules: ["net"] }, 1, "static", 22, 140, 140)
ok(autoHideBay.depth >= 32 && autoHideBay.width >= 190, "effectiveBay auto-sizes fold-in bay with modules", autoHideBay)
const extBay = NotchFit.effectiveBay({ pos: 0.5, width: 120, depth: 14, slope: 12, behavior: "extend", modules: ["net"] }, 1, "static", 22, 140, 160)
ok(extBay.depth >= 32 && extBay.width >= 210, "effectiveBay expands bay width/depth cleanly to fit modules", extBay)
const behPreserved = NEdit.applyNotchEdit({
    bars: { top: { enabled: true, edge: "top", notches: [{ edge: "bottom", pos: 0.5, width: 200, depth: 16, slope: 12 }] } }
}, "top", 0, { pos: 0.5, width: 200, depth: 16, slope: 12, behavior: "extend", trigger: "event", events: ["music", "agents"] }, "top")
ok(behPreserved.layout.bars.top.notches[0].behavior === "extend" && behPreserved.layout.bars.top.notches[0].events.includes("agents"),
   "applyNotchEdit preserves per-notch behavior, trigger & events")

// 5. Quickshell smoke mount (uses real WAYLAND_DISPLAY if available for PanelWindow, or checks via headless offscreen fallback)
const hasWayland = Boolean(process.env.WAYLAND_DISPLAY && process.env.XDG_RUNTIME_DIR)
const dir = mkdtempSync(join(tmpdir(), "perimeter-smoke-"))
try {
    const shellDir = join(dir, "shell"), stateDir = join(dir, "st")
    const runtimeDir = hasWayland ? process.env.XDG_RUNTIME_DIR : join(dir, "rt")
    mkdirSync(shellDir, { recursive: true }); mkdirSync(stateDir, { recursive: true })
    if (!hasWayland) mkdirSync(runtimeDir, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules
import qs.modules.editor

ShellRoot {
    id: r
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    function findObj(obj, pred, depth) {
        if (!obj || (depth || 0) > 12) return null
        if (pred(obj)) return obj
        const d = (depth || 0) + 1
        if (obj.children) {
            for (let i = 0; i < obj.children.length; i++) {
                const hit = findObj(obj.children[i], pred, d)
                if (hit) return hit
            }
        }
        if (obj.contentItem) {
            const hit = findObj(obj.contentItem, pred, d)
            if (hit) return hit
        }
        return null
    }
    function applyTestLayout() {
        ShellState.layout = Object.assign({}, ShellState.layout, {
            bars: Object.assign({}, ShellState.layout.bars, {
                top: { enabled: true, edge: "top", shape: "notch", attach: "floating", height: 32, gapsOut: 6, islandGap: 8, exclusiveZone: true, notches: [{ edge: "bottom", pos: 0.5, width: 260, depth: 14, slope: 16, modules: ["volume"], behavior: "extend", trigger: "hover+click" }], left: ["workspaces"], center: ["bento", "clock"], right: ["tray", "net"] },
                left: { enabled: true, edge: "left", shape: "notch", attach: "floating", width: 38, gapsOut: 6, islandGap: 8, exclusiveZone: true, notches: [{ edge: "right", pos: 0.5, width: 180, depth: 14, slope: 16 }], top: ["workspaces"], center: ["clock"], bottom: [] }
            }),
            corners: { tl: ["settings"], tr: ["bento", "notifications", "net"], bl: [], br: [] }
        })
        Ui.editMode = true
    }
    Component.onCompleted: applyTestLayout()
    Connections {
        target: ShellState
        function onLoadedChanged() { if (ShellState.loaded) r.applyTestLayout() }
    }
    PerimeterHost { id: ph }
    DynamicBar { id: dyBar; screen: Quickshell.screens[0]; barId: "top"; edge: "top" }
    LiveBarEditor { id: ed }
    Timer {
        interval: 1000; running: true
        onTriggered: {
            if (!Ui.barRects || Object.keys(Ui.barRects).length === 0) { r.fail("Ui.barRects empty in editMode"); return }
            if (!Ui.cornerSizes || !Ui.cornerSizes[Quickshell.screens[0].name + ":tl"]) { r.fail("D-005 Ui.cornerSizes missing tl"); return }
            if (!ed.overlay || !ed.toolbar || !ed.cornerToolbar) { r.fail("EditPerimeterOverlay, NotchToolbar or CornerToolbar alias missing"); return }
            if (!ed.overlay.notchItems || ed.overlay.notchItems.length < 2) { r.fail("notchItems missing top/left notches"); return }
            if (!ed.overlay.maskRects || ed.overlay.maskRects.grips.length < 2 || ed.overlay.maskRects.hnds.length < 6) {   // 3 per notch, 2 notches
                r.fail("maskRects grips or unselected primary hnds missing"); return
            }
            Ui.selectedCorner = { cornerId: "tl", screen: Quickshell.screens[0], x: 6, y: 6, w: 80, h: 52 }
            const arcChip = r.findObj(ed.cornerToolbar, o => o.text === "ARC")
            const fullChip = r.findObj(ed.cornerToolbar, o => o.text === "FULL")
            if (!arcChip || !fullChip || !ed.cornerToolbar.anchorRect) { r.fail("CornerToolbar ARC/FULL chips or anchorRect missing"); return }
            Ui.selectedCorner = null
            Ui.selectedNotch = { barId: "top", index: 0, screen: Quickshell.screens[0] }
            if (!ed.toolbar.anchorRect) { r.fail("D-006 NotchToolbar anchorRect missing"); return }
            if (ed.toolbar.margins.top - (ed.toolbar.anchorRect.y + ed.toolbar.anchorRect.h) < 34) {
                r.fail("NotchToolbar does not clear outer depth handle by >= 34px"); return
            }
            const sharpChip = r.findObj(ed.toolbar, o => o.text === "SHARP")
            const roundChip = r.findObj(ed.toolbar, o => o.text === "ROUND")
            const modeChip = r.findObj(ed.toolbar, o => o.text === "FOLD-IN")
            const expandChip = r.findObj(ed.toolbar, o => o.text === "EXTEND")
            const hideHovChip = r.findObj(ed.toolbar, o => o.text === "FOLD-AWAY")
            const musicChip = r.findObj(ed.toolbar, o => o.text === "MUSIC")
            const agentsChip = r.findObj(ed.toolbar, o => o.text === "AGENTS")
            const legacyChip = r.findObj(ed.toolbar, o => o.text === "R0" || o.text === "R8" || o.text === "R14")
            if (!sharpChip || !roundChip || !modeChip || !expandChip || !hideHovChip || !musicChip || !agentsChip || legacyChip) {
                r.fail("NotchToolbar missing updated rounding/mode/event chips"); return
            }

            // Verify live drag & resize preserve delegate identity + mask=null + update ShellState.layout
            const gripBefore = r.findObj(ed.overlay, o => o.objectName === "notchGrip")
            if (!gripBefore) { r.fail("notchGrip missing before drag"); return }
            ed.overlay.beginHandle(ed.overlay.notchItems[0], "body", Qt.point(960, 44))
            ed.overlay.moveHandle(Qt.point(1200, 44), 0)
            if (ed.overlay.mask !== null) { r.fail("EditPerimeterOverlay mask not full-screen during active notchDrag"); return }
            if (r.findObj(ed.overlay, o => o.objectName === "notchGrip") !== gripBefore) {
                r.fail("notchGrip delegate was destroyed mid-drag"); return
            }
            const hud = r.findObj(ed.overlay, o => o.objectName === "notchHud")
            const hudLbl = r.findObj(ed.overlay, o => o.objectName === "notchHudLabel")
            if (!hud || !hudLbl || hudLbl.text.indexOf("W 260") < 0) {
                r.fail("D-003 notchHud missing or bad text during move: " + (hudLbl ? hudLbl.text : "none"))
                return
            }
            ed.overlay.commitHandle()
            const movedPos = Number(ShellState.layout.bars.top.notches[0].pos)
            if (!(movedPos > 0.55)) { r.fail("Notch body drag did not move pos: " + movedPos); return }

            ed.overlay.beginHandle(ed.overlay.notchItems[0], "depth", Qt.point(1200, 44))
            ed.overlay.moveHandle(Qt.point(1200, 62), 0)
            ed.overlay.commitHandle()
            const resizedDepth = Number(ShellState.layout.bars.top.notches[0].depth)
            if (!(resizedDepth >= 30)) { r.fail("Notch depth resize did not increase depth: " + resizedDepth); return }

            // Expander isolation vs notch overlay & LiveBarEditor +Expander + ExpanderInspectorTab parity
            dyBar.notifyExpander("top.right.expander", true)
            if (dyBar.bayHasOpenOverlay(0)) { r.fail("unrelated expander coupled to notch bay 0"); return }
            dyBar.notifyExpander("overflow:notch0", true)
            if (!dyBar.bayHasOpenOverlay(0)) { r.fail("notch overflow did not retain notch bay 0"); return }

            ed.addExpander()
            if ((ShellState.layout.bars.top.right || []).indexOf("expander") < 0) {
                r.fail("LiveBarEditor.addExpander did not add expander to top.right"); return
            }
            ShellState.toggleExpanderModule("top", "top.right.expander", "volume", true)
            if ((ShellState.layout.bars.top.notches[0].modules || []).indexOf("volume") >= 0) {
                r.fail("toggleExpanderModule left volume inside notch bay 0"); return
            }
            if ((ShellState.layout.moduleOverrides["top.right.expander"].modules || []).indexOf("volume") < 0) {
                r.fail("toggleExpanderModule did not add volume to expander"); return
            }
            ShellState.setModule("top.right.expander", "panelStyle", "detached")
            Ui.selectedNotch = null
            Ui.selected = { key: "expander", section: "right", moduleKey: "top.right.expander", barId: "top", x: 1600, w: 40, y: 40, h: 20, screen: Quickshell.screens[0] }
            Ui.previewExpanderKey = "top.right.expander"
            const detachedChip = r.findObj(ed.inspector, o => o.text === "OWN BACKGROUND")
            const showOnLabel = r.findObj(ed.inspector, o => o.text === "SHOW ON")
            if (!detachedChip || !showOnLabel) {
                r.fail("ExpanderInspectorTab missing OWN BACKGROUND or SHOW ON controls"); return
            }

            // fold-away notch stays visible at progress=0 in Ui.editMode (never folds to depth 0 while editing)
            ShellState.theme = Object.assign({}, ShellState.theme, { reducedMotion: true })
            const foldNotch = Object.assign({}, ShellState.layout.bars.top.notches[0], { behavior: "fold-away" })
            const Lfold = ShellState.clone(ShellState.layout)
            Lfold.bars.top.notches[0] = foldNotch
            ShellState.layout = Lfold
            if (!(dyBar.notchDepth >= 30)) { r.fail("fold-away notch collapsed in editMode: " + dyBar.notchDepth); return }

            console.log("CHECK_OK perimeter-edit-offscreen")
            Qt.quit()
        }
    }
}
`)
    if (hasWayland) {
        const env = Object.assign({}, process.env, { XDG_STATE_HOME: stateDir, HOME: dir })
        const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 15000 })
        const out = (res.stdout || "") + "\n" + (res.stderr || "")
        const badWarn = out.split("\n").filter(l =>
            !/(Unable to find hyprland socket|quickshell\.service\.(pipewire|mpris|notifications)|setting window masks|failed to load OpenGL|QRhi)/.test(l)
            && /WARN.*(TypeError|ReferenceError|Cannot|Unable|module failed|Required property|Binding loop)|ERROR:|WARN scene:/i.test(l)
        )
        ok(res.status === 0 && out.includes("CHECK_OK perimeter-edit-offscreen") && badWarn.length === 0,
           "Quickshell PerimeterHost + CornerDock + LiveBarEditor + EditPerimeterOverlay + NotchToolbar smoke test",
           { status: res.status, badWarn, tail: out.split("\n").slice(-15) })
    } else {
        ok(true, "Wayland PanelWindow smoke skipped in headless CI (no WAYLAND_DISPLAY)")
    }
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(failed ? failed + " failing" : "all cases pass")
process.exit(failed ? 1 : 0)
