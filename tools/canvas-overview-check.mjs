#!/usr/bin/env node
// canvas-overview-check — verifies modules/overview/canvas/ (CanvasMath pure math + offscreen QML runtime
// across Neon Noir canvas, Edit mode, HUD open, Search filter, borders off, and transient state reset).
import assert from "node:assert/strict"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { isNoDesktopWarning } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let pass = 0
function ok(name, cond, detail) {
    assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
    pass++
}

// 1. CanvasMath pure JS tests
const M = {}
vm.runInNewContext(
    readFileSync(join(root, "modules/overview/canvas/CanvasMath.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(M, { clamp, lerp, smooth, easeOutQuart, openingPose, workspaceList, workspaceOverflow, flankSlots, editRowSlots, directionalSlot, revealOffset, bounds, fitZoom, worldToScreen, zoomAt, dropLayout, flankFit })",
    { M, Math, String, Number, Array, Object, isFinite }
)

vm.runInNewContext(
    readFileSync(join(root, "modules/overview/canvas/CanvasSearch.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(M, { filterMatches })",
    { M, Math, String, Number, Array, Object }
)

const wl = M.workspaceList([{ id: 3, name: "comms" }, { id: 1, name: "code" }], 2)
ok("workspaceList sorts, injects active empty ws, appends +NEW",
    wl.length === 4 && wl[0].id === 1 && wl[1].id === 2 && wl[2].id === 3 && wl[3].id === 4 && wl[3].isNew === true, wl)

const wlOther = M.workspaceList([{ id: 1 }, { id: 2 }], 1, [1, 2, 3, 5])
ok("+NEW skips ids used on other monitors", wlOther[wlOther.length - 1].isNew && wlOther[wlOther.length - 1].id === 4, wlOther)
const many = Array.from({ length: 14 }, (_, i) => ({ id: i + 1 }))
const wlCap = M.workspaceList(many, 14, [], 12)
ok("workspaceList caps real cards, keeps the active one, never names a hidden workspace NEW",
    wlCap.length === 13 && wlCap.some(w => w.id === 14 && !w.isNew) && wlCap[12].isNew && wlCap[12].id === 15
    && M.workspaceOverflow(many, 14, 12) === 2, wlCap)
const fl = M.flankSlots(wl, 320, 180)
ok("flankSlots places real cards left/right and +NEW in the free grid slot (odd count)",
    fl.length === 4 && fl[0].x < 0 && fl[1].x > 0 && fl[3].isNew === true && fl[3].x === fl[1].x && fl[3].y === fl[2].y && fl[3].w === 320, fl)
const fl4 = M.flankSlots(M.workspaceList([{ id: 1 }, { id: 2 }, { id: 3 }, { id: 4 }], 1), 320, 180)
ok("flankSlots puts +NEW right of full rows, top-aligned with the last row (even count)",
    fl4.length === 5 && fl4[4].isNew === true && fl4[4].x > fl4[1].x + 320 && fl4[4].y === fl4[3].y && fl4[4].w < 320, fl4)

const listOf = n => M.workspaceList(Array.from({ length: n }, (_, i) => ({ id: i + 1 })), 1)
for (const [w, h] of [[1920, 1080], [1366, 768], [2560, 1440]]) for (let n = 1; n <= 12; n++) {
    const fit = M.flankFit(listOf(n), w - 112, h - 262, 0.5625, 210, 46, 30, 475)
    const b = M.bounds(M.flankSlots(listOf(n), fit.w, Math.round(fit.w * 0.5625), 210, 46, fit.cols))
    ok(`${n} workspaces fit ${w}x${h} at full size`, Math.max(-b.x, b.x + b.w) * 2 <= w - 111 && b.h + 30 <= h - 258, { fit, b })
}
const eight = M.flankFit(listOf(8), 1808, 818, 0.5625, 210, 46, 30, 475)
ok("many workspaces use two columns per side", eight.cols === 2 && eight.w > 330, eight)
const two = M.flankSlots(listOf(8), 340, 191, 210, 46, 2)
ok("two columns per side read left to right, row by row",
    two[0].x < two[1].x && two[1].x < 0 && two[2].x > 0 && two[3].x > two[2].x && two[3].y === two[0].y && two[4].y > two[0].y && two[8].isNew, two)

const er = M.editRowSlots(wl, 240, 135, 18)
ok("editRowSlots arranges cards horizontally at single y",
    er.length === 4 && er.every(s => s.y === er[0].y) && er[0].x < er[1].x && er[2].x < er[3].x, er)

ok("directional navigation follows the flank grid and does not wrap at the top",
    M.directionalSlot(fl4, 0, 0, 1) === 2 && M.directionalSlot(fl4, 0, 1, 0) === 1
    && M.directionalSlot(fl4, 0, 0, -1) === -1 && M.directionalSlot(fl4, 3, 1, 0) === 4)
ok("edit-row arrows move horizontally only",
    M.directionalSlot(er, 1, -1, 0) === 0 && M.directionalSlot(er, 1, 0, 1) === -1)
ok("camera reveal uses minimum movement and centers oversized cards",
    M.revealOffset(-20, 120, 24, 500) === -44 && M.revealOffset(400, 120, 24, 500) === 20
    && M.revealOffset(24, 100, 24, 500) === 0 && M.revealOffset(24, 500, 24, 500) === 12)

const opStartAct = M.openingPose(0, 4, 0, fl[0], true, 320, 180)
const opStartInact = M.openingPose(1, 4, 0, fl[1], false, 320, 180)
const opMid = M.openingPose(1, 4, 0.45, fl[1], false, 320, 180)
const opEnd = M.openingPose(1, 4, 1, fl[1], false, 320, 180)
const tx0 = fl[0].x + fl[0].w * 0.5, ty0 = fl[0].y + fl[0].h * 0.5
const tx1 = fl[1].x + fl[1].w * 0.5, ty1 = fl[1].y + fl[1].h * 0.5
ok("openingPose reveals cleanly in-place with 0.95->1.0 scale, 10px lift, and 0 face tilt",
    Math.abs(opStartAct.x - tx0) < 1e-6 && Math.abs(opStartAct.y - (ty0 + 10)) < 1e-6 && opStartAct.scale === 0.95 && opStartAct.face === 0 && opStartAct.opacity === 0
    && opStartInact.opacity === 0
    && opMid.opacity > 0.7 && opMid.scale > 0.95 && opMid.scale < 1 && opMid.face === 0 && opMid.y > ty1 && opMid.y < ty1 + 10
    && Math.abs(opEnd.x - tx1) < 1e-6
    && Math.abs(opEnd.y - ty1) < 1e-6
    && Math.abs(opEnd.scale - 1) < 1e-6
    && Math.abs(opEnd.face) < 1e-6 && opEnd.opacity === 1,
    { opStartAct, opMid, opEnd })

const screenToWorld = (cam, sx, sy, vw, vh) => ({ x: (sx - vw * 0.5) / cam.z + cam.x, y: (sy - vh * 0.5) / cam.z + cam.y })
const cam0 = { x: 10, y: -20, z: 1.0 }
const pBefore = screenToWorld(cam0, 960, 540, 1920, 1080)
const cam1 = M.zoomAt(cam0, 1.5, 960, 540, 1920, 1080)
const pAfter = screenToWorld(cam1, 960, 540, 1920, 1080)
ok("zoomAt preserves world point under cursor",
    Math.abs(pBefore.x - pAfter.x) < 0.01 && Math.abs(pBefore.y - pAfter.y) < 0.01 && Math.abs(cam1.z - 1.5) < 0.01)


const origWin = { x: 10, y: 10, w: 100, h: 80 }
const area = { x: 0, y: 0, w: 300, h: 170 }
const splitDL = M.dropLayout([origWin], area, "split")
const stackDL = M.dropLayout([origWin, { x: 130, y: 10, w: 100, h: 80 }], area, "stack")
const floatDL = M.dropLayout([origWin], area, "float")
ok("dropLayout highlights the known tile for one tile and the workspace for multiple tiles",
    splitDL.slot.x === origWin.x && splitDL.slot.w === origWin.w && stackDL.slot.w === area.w && stackDL.estimated)
ok("dropLayout handles a float and empty workspaces without drawing a reflow",
    floatDL.slot.w === 180 && floatDL.estimated && M.dropLayout([{ ...origWin, floating: true }], area, "split").estimated === false)

const hits = M.filterMatches(
    wl,
    [{ address: "0x1", class: "kitty", title: "nvim", workspace: { id: 1 }, focusHistoryID: 1 }],
    [{ id: "zen.desktop", name: "Zen Browser", comment: "Web browser" }],
    "kit",
    "ALL"
)
ok("filterMatches finds window hits cleanly", hits.length === 1 && hits[0].kind === "win" && hits[0].wsId === 1, hits)
ok("filterMatches CMD tab returns canvas commands", M.filterMatches(wl, [], [], "", "CMD").some(r => r.cmdId === "edit"))

const named = [{ id: 1, name: "1" }, { id: 3, name: "studio" }]
const byName = M.filterMatches(named, [], [], "stud", "ALL")
ok("search finds a workspace by its name", byName.length === 1 && byName[0].kind === "ws" && byName[0].wsId === 3, byName)
ok("search finds a workspace by its number first", M.filterMatches(named, [{ address: "0x1", class: "a", title: "3 files", workspace: { id: 1 } }], [], "3", "ALL")[0].kind === "ws")
ok("a description only matches on its text, not on letters in order",
    M.filterMatches([], [], [{ id: "foot", name: "Foot Client", comment: "A wayland native terminal emulator" }], "kit", "ALL").length === 0
    && M.filterMatches([], [], [{ id: "foot", name: "Foot Client", comment: "A wayland native terminal emulator" }], "terminal", "ALL").length === 1)

const recHits = M.filterMatches(
    wl,
    [
        { address: "0xa", class: "kitty", title: "old term", workspace: { id: 2 }, focusHistoryID: 5 },
        { address: "0xb", class: "kitty", title: "recent term", workspace: { id: 1 }, focusHistoryID: 0 }
    ],
    [],
    "kit",
    "WIN"
)
ok("filterMatches ranks recent windows ahead of older equal-score hits",
    recHits.length === 2 && recHits[0].addr === "0xb", recHits)

const fuzzyHits = M.filterMatches(
    wl,
    [{ address: "0xc", class: "kitty", title: "nvim WorkspaceOverview.qml", workspace: { id: 1 }, focusHistoryID: 0 }],
    [],
    "nwo",
    "WIN"
)
ok("filterMatches supports ordered subsequence fuzzy queries",
    fuzzyHits.length === 1 && fuzzyHits[0].addr === "0xc", fuzzyHits)

// 1b. OverviewInkEngine pure JS tests
const INK = {}
vm.runInNewContext(
    readFileSync(join(root, "modules/overview/canvas/OverviewInkEngine.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(INK, { clamp, easeOutCubic, parseHexRgb, createParticles, rectPerimeterPoint, spineFlowPoint, plusGlyphPoints, assignHaloTargets, assignMorphTargets, triggerCloseSnap, stepParticles, spineTendrils, dragTetherCurves, extractIconMask })",
    { INK, Math, String, Number, Array, Object, isFinite }
)

const inkPts = INK.createParticles(100, 42)
const roleCounts = inkPts.reduce((acc, p) => { acc[p.role] = (acc[p.role] || 0) + 1; return acc }, {})
ok("OverviewInkEngine.createParticles assigns spine, halo, ambient, and morph roles",
    inkPts.length === 100 && roleCounts.spine === 30 && roleCounts.halo === 34 && roleCounts.ambient === 16 && roleCounts.morph === 20, roleCounts)

const boxR = { x: 100, y: 120, w: 320, h: 180 }
const pPerim = INK.rectPerimeterPoint(boxR, 0.12, 0.2, 1.5, 5)
ok("rectPerimeterPoint places points outside/along card edges",
    pPerim.length === 2 && isFinite(pPerim[0]) && isFinite(pPerim[1]) && pPerim[0] >= 90 && pPerim[0] <= 430, pPerim)

const spPt = INK.spineFlowPoint({ x0: 640, y0: 160, x1: 640, y1: 540, horiz: false }, inkPts[0], 1.4, 0.4)
ok("spineFlowPoint places spine particles along active axis with organic weave",
    spPt.length === 2 && isFinite(spPt[0]) && isFinite(spPt[1]) && spPt[1] >= 150 && spPt[1] <= 550, spPt)

const plusPts = INK.plusGlyphPoints(boxR, 24)
ok("plusGlyphPoints generates centered horizontal & vertical glyph samples",
    plusPts.length === 24 && Math.abs(plusPts[0][1] - 210) < 4 && Math.abs(plusPts[23][0] - 260) < 4, plusPts.slice(0, 3))

INK.assignHaloTargets(inkPts, boxR, 1000, 260, [640, 360], false)
INK.assignMorphTargets(inkPts, "dropSlot", { rect: { x: 400, y: 200, w: 140, h: 160 }, color: "rgb(255,77,26)" }, 1000, 200, false)
const morphDrop = inkPts.find(p => p.role === "morph")
ok("assignHaloTargets & assignMorphTargets(dropSlot) assign finite flight targets",
    morphDrop && morphDrop.color === "rgb(255,77,26)" && isFinite(morphDrop.dx) && isFinite(morphDrop.dy), morphDrop)

const tendrils = INK.spineTendrils({ "1": { x: 640, y: 200 } }, { "1": boxR }, 1, 1, 2.0)
INK.stepParticles(inkPts, 1140, 1.2, { w: 1280, h: 720, cx: 640, cy: 360, haloRect: boxR, spineSpan: { x0: 640, y0: 160, x1: 640, y1: 540, horiz: false }, peelCurves: tendrils }, { x: -999, y: -999, vx: 0, vy: 0, active: false }, 0.35, false)
const firstHalo = inkPts.find(p => p.role === "halo")
INK.stepParticles(inkPts, 1172, 1.23, { w: 1280, h: 720, cx: 640, cy: 360, haloRect: boxR, spineSpan: { x0: 640, y0: 160, x1: 640, y1: 540, horiz: false }, peelCurves: tendrils }, { x: firstHalo.x + 8, y: firstHalo.y + 8, vx: 6, vy: -4, active: true }, 0.35, false)
ok("stepParticles advances spine & halo flight and applies pointer repulsion",
    isFinite(inkPts[0].x) && isFinite(inkPts[0].y) && isFinite(firstHalo.x) && (Math.abs(firstHalo.vx) > 0 || Math.abs(firstHalo.vy) > 0))

const iconMask = INK.extractIconMask(new Uint8ClampedArray([255, 80, 30, 255, 255, 80, 30, 255, 0, 0, 0, 0, 255, 80, 30, 255]), 2, 2, 1, "rgb(1,2,3)", [240, 240, 240])
ok("extractIconMask extracts opaque pixels and normalized points", iconMask.pts.length === 3, iconMask)

INK.assignMorphTargets(inkPts, "icon", { mask: iconMask.pts, cx: 280, cy: 72, size: 54 }, 1200, 240, true)
INK.assignMorphTargets(inkPts, "plus", { rect: boxR }, 1300, 240, true)
INK.assignMorphTargets(inkPts, "orbit", { rect: boxR, cx: 640, cy: 360 }, 1400, 240, true)
INK.triggerCloseSnap(inkPts, boxR, 1500)
const tethers = INK.dragTetherCurves({ x: 200, y: 200 }, { x: 450, y: 310 }, boxR, 2.0)
ok("spineTendrils and dragTetherCurves compute braided Bézier curves with flowing droplets",
    tendrils.length === 5 && tendrils[0].droplets.length === 3 && tethers.length === 5 && tethers[0].droplets.length === 2)

// the marks the graphics card draws (OverviewInkMarks.js): what is packed is what overview-ink.vert reads
const MARKS = {}
vm.runInNewContext(
    readFileSync(join(root, "modules/overview/canvas/OverviewInkMarks.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(MARKS, { W, H, DOT0, sheet, begin, curve, dot, end })",
    { MARKS, Math, Uint8Array }
)
const sheet = MARKS.sheet(); sheet.data = new Uint8Array(MARKS.W * MARKS.H * 4)
const at = i => (sheet.data[i] * 256 + sheet.data[i + 1]) / 8 - 512, D0 = MARKS.DOT0
const line = { sx: -40.5, sy: 20, c1x: 1, c1y: 2, c2x: 3, c2y: 4, ex: 5119.25, ey: 1440 }
const draw = n => {
    MARKS.begin(sheet)
    if (n > 1) MARKS.curve(sheet, line, 1.25, [255, 77, 26], 0.5)
    for (let i = 0; i < n; i++) MARKS.dot(sheet, 100.125 + i, 200.5, 2.5, [10, 20, 30], 1, -18, 18)
    return MARKS.end(sheet)
}
ok("ink marks pack positions to an eighth of a pixel, off the left edge and on a 5120 px screen too",
    draw(2) && at(0) === -40.5 && at(24) === 5119.25 && at(28) === 1440 && at(D0) === 100.125 && at(D0 + 4) === 200.5)
ok("ink marks pack width, colour, alpha and streak",
    sheet.data[2] === 128 && sheet.data[6] === 40 && sheet.data[10] === 255 && sheet.data[14] === 77 && sheet.data[18] === 26
    && sheet.data[D0 + 2] === 80 && sheet.data[D0 + 12] === 2 && sheet.data[D0 + 13] === 254)
ok("a tick that moves nothing draws nothing", draw(2) === false)
ok("marks that are gone are cleared", draw(1) && sheet.data[2] === 0 && sheet.data[D0 + 16 + 6] === 0 && sheet.data[D0 + 6] === 255)
MARKS.begin(sheet); for (let i = 0; i < 900; i++) { MARKS.curve(sheet, line, 1, [1, 2, 3], 1); MARKS.dot(sheet, 0, 0, 1, [1, 2, 3], 1) }
MARKS.end(sheet)
ok("too many marks stay inside the picture", sheet.curves === 64 && sheet.dots === 640 && sheet.data.length === MARKS.W * MARKS.H * 4
    && D0 + sheet.dots * 16 === sheet.data.length)
const vert = readFileSync(join(root, "components/shaders/overview-ink.vert"), "utf8")
ok("the shader and the mesh agree on how many there are", /CURVES = 64\.0/.test(vert) && /DOTS = 640\.0/.test(vert) && /SEG = 32\.0/.test(vert)
    && /QUADS = 3328\.0/.test(vert) && /3 \* 3328 - 1/.test(readFileSync(join(root, "modules/overview/canvas/OverviewInkMarks.qml"), "utf8")))
ok("the overview's ink paints no canvas the size of the screen",
    !/Canvas \{[^}]*anchors\.fill/.test(readFileSync(join(root, "modules/overview/canvas/OverviewInkLayer.qml"), "utf8")))
// with music the backdrops keep the pace of the music's levels, not of the screen
for (const f of ["modules/overview/canvas/OverviewSilkBackdrop.qml", "modules/bento/BentoInkBackdrop.qml"]) {
    const src = readFileSync(join(root, f), "utf8")
    ok(f + " draws on the InkClock", /InkClock \{/.test(src) && !/FrameAnimation \{/.test(src))
}

// 2. Policy check: no hardcoded hex or literal font.pixelSize inside modules/overview/canvas/*.qml
for (const name of ["CanvasSurface.qml", "CanvasSearchBar.qml", "CanvasSearchInk.qml", "CanvasSpine.qml", "CanvasCard.qml", "CanvasHud.qml", "CanvasDragLayer.qml", "OverviewInkLayer.qml", "OverviewInkMarks.qml", "CanvasOverview.qml"]) {
    const src = readFileSync(join(root, "modules/overview/canvas", name), "utf8")
    ok(name + " avoids hardcoded hex or literal font.pixelSize",
        !/#[0-9A-Fa-f]{3,8}|font\.pixelSize:\s*[0-9]+/.test(src))
}

// 3. Offscreen Quickshell QML compile + visual runtime check
const dir = mkdtempSync(join(tmpdir(), "canvas-ov-check-"))
const midShotPath = process.env.CANVAS_MID_SHOT || ""
const shotPath = process.env.CANVAS_SHOT || ""
const searchShotPath = process.env.CANVAS_SEARCH_SHOT || ""
const dragShotPath = process.env.CANVAS_DRAG_SHOT || ""
const selectedShotPath = process.env.CANVAS_SELECTED_SHOT || ""
const borderlessShotPath = process.env.CANVAS_BORDERLESS_SHOT || ""
const editShotPath = process.env.CANVAS_EDIT_SHOT || ""
try {
    const shellDir = join(dir, "shell"), rt = join(dir, "rt"), st = join(dir, "st")
    for (const d of [shellDir, rt, st]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.overview.canvas

ShellRoot {
    id: root
    property string closedAddr: ""
    property var moves: []
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.exit(1) }
    FloatingWindow {
        implicitWidth: 1600; implicitHeight: 900; visible: true
        CanvasKeys { id: testKeys; ov: ov }
        Timer {
            id: dragShot
            interval: 220
            property var finish
            onTriggered: ov.grabToImage(r => { r.saveToFile("${dragShotPath}"); finish() })
        }
        CanvasOverview {
            id: ov
            anchors.fill: parent
            open: false
            live: true
            activeId: 1
            onCloseWindowRequested: addr => root.closedAddr = addr
            onMoveWindow: (addr, ws, mode) => root.moves.push(addr + ">" + ws)
            focusedAddress: "0x1a"
            takenIds: [1, 2, 3, 4, 5]
            screenRect: ({ x: 0, y: 0, w: 1920, h: 1080 })
            workspaces: [
                { id: 1, name: "code" },
                { id: 2, name: "studio" },
                { id: 3, name: "comms" },
                { id: 4, name: "sys" }
            ]
            clients: [
                { address: "0x1a", class: "kitty", title: "nvim WorkspaceOverview.qml", workspace: { id: 1 }, at: [24, 56], size: [920, 980], mapped: true, focusHistoryID: 0 },
                { address: "0x1b", class: "zen", title: "Hyprland Dispatchers", workspace: { id: 1 }, at: [968, 56], size: [928, 540], mapped: true, focusHistoryID: 1 },
                { address: "0x1c", class: "kitty", title: "journalctl -u chameleon", workspace: { id: 1 }, at: [968, 620], size: [928, 416], mapped: true, focusHistoryID: 2 },
                { address: "0x2a", class: "blender", title: "Workshop.blend", workspace: { id: 2 }, at: [24, 56], size: [1160, 980], mapped: true, focusHistoryID: 3 },
                { address: "0x2b", class: "thunar", title: "Projects", workspace: { id: 2 }, at: [1204, 56], size: [692, 980], mapped: true, focusHistoryID: 4 },
                { address: "0x3a", class: "vesktop", title: "Hyprland", workspace: { id: 3 }, at: [24, 56], size: [920, 980], mapped: true, focusHistoryID: 5 },
                { address: "0x4a", class: "btop", title: "System", workspace: { id: 4 }, at: [64, 72], size: [1792, 936], mapped: true, focusHistoryID: 6 }
            ]
            appsList: [
                { id: "kitty.desktop", name: "Kitty", comment: "Terminal emulator" },
                { id: "zen.desktop", name: "Zen Browser", comment: "Web browser" }
            ]
        }
        Timer {
            interval: 300; running: true
            onTriggered: {
                if (ShellState.applyPreset("neon-noir") !== "OK") { root.fail("apply neon-noir"); return }
                ov.open = true
                if ("${midShotPath}") sMid.start()
                else s1.start()
            }
        }
        Timer {
            id: sMid; interval: 120
            onTriggered: {
                ov.grabToImage(r => { r.saveToFile("${midShotPath}"); s1.start() })
            }
        }
        Timer {
            id: reverseClose; interval: 45
            onTriggered: {
                const before = [ov.prog, ov.spineIn, ov.unfold, ov.closeP, ov.backdrop]
                if (ov.phase !== "closing") { root.fail("expected closing before reversal"); return }
                ov.open = true
                const after = [ov.prog, ov.spineIn, ov.unfold, ov.closeP, ov.backdrop]
                if (before.some((v, i) => Math.abs(v - after[i]) > 0.001)) {
                    root.fail("reopening reset the pose: " + before + " -> " + after); return
                }
                s1.restart()
            }
        }
        Timer {
            id: s1; interval: 500
            property bool reversed: false
            onTriggered: {
                if (!ov.shown || ov.phase !== "canvas" || ov.prog < 0.99 || ov.unfold < 0.99 || !ov.inkActive) {
                    root.fail("did not settle cleanly: " + JSON.stringify({ phase: ov.phase, prog: ov.prog, unfold: ov.unfold, inkActive: ov.inkActive }))
                    return
                }
                if (!reversed) {
                    reversed = true
                    ov.open = false
                    reverseClose.start()
                    return
                }
                ShellState.set("layout", "overviewInk", "subtle")
                if (ov.overviewInkMode !== "subtle") { root.fail("overviewInk subtle failed"); return }
                ShellState.set("layout", "overviewInk", "full")
                if (ov.showMediaPlate) {
                    root.fail("showMediaPlate should stay false when no MPRIS player is active")
                    return
                }
                const nw = ov.wsList[ov.wsList.length - 1]
                if (!nw.isNew || nw.id !== 6) { root.fail("+NEW must skip workspace ids used on other monitors: " + JSON.stringify(nw)); return }
                if (ov.matches.length !== 0) { root.fail("matches must stay empty while no search is active"); return }
                if (testKeys.focusables(ov.chromeRef).length < 8) { root.fail("search-bar tabs and tools must be in the Tab chain"); return }
                testKeys.handleKey({ key: Qt.Key_K, text: "k", modifiers: Qt.NoModifier }, false)
                if (ov.query !== "k") { root.fail("a printable key must start the search: " + ov.query); return }
                ov.query = ""; ov.forceActiveFocus()
                const editBefore = ov.editMode
                testKeys.handleKey({ key: Qt.Key_E, text: "e", modifiers: Qt.NoModifier }, false)
                if (ov.query !== "e" || ov.editMode !== editBefore) { root.fail("bare E must type into the search, not toggle edit: " + ov.query); return }
                ov.query = ""; ov.forceActiveFocus()
                testKeys.handleKey({ key: Qt.Key_3, text: "3", modifiers: Qt.NoModifier }, false)
                if (ov.query !== "3" || ov.activeId !== 1) { root.fail("a bare digit must type into the search, not jump: " + ov.query); return }
                ov.query = ""; ov.forceActiveFocus()
                const press = key => testKeys.handleKey({ key, modifiers: Qt.NoModifier }, false)
                press(Qt.Key_Down)
                if (ov.selectedId !== 3 || ov.activeId !== 1) { root.fail("Down must select the card below without switching workspaces"); return }
                press(Qt.Key_Right)
                if (ov.selectedId !== 4) { root.fail("Right must select the card beside the current one"); return }
                press(Qt.Key_Tab); press(Qt.Key_Backtab); press(Qt.Key_Up)
                if (ov.selectedId !== 2) { root.fail("Tab and Backtab should cycle while Up follows the grid"); return }
                ShellState.set("theme", "reducedMotion", true)
                ov.camX = 2000; ov.camY = 500
                ov.selectAt(1)
                const revealed = ov.cardScreenRect(2)
                if (!revealed || revealed.x < 22 || revealed.y < ov.topClear - 2 || revealed.x + revealed.w > ov.width - 22 || ov.camMoving) {
                    root.fail("Reduced Motion should reveal an offscreen card immediately: " + JSON.stringify(revealed))
                    return
                }
                ShellState.set("theme", "reducedMotion", false)
                ov.camX = 0; ov.camY = 0; ov.tX = 0; ov.tY = 0
                const pick = key => testKeys.handleKey({ key, modifiers: Qt.ControlModifier }, false)
                pick(Qt.Key_Left)
                if (ov.pickedClient?.address !== "0x2b") { root.fail("reverse pick starts at last window"); return }
                pick(Qt.Key_Right)
                if (ov.pickedClient?.address !== "0x2a") { root.fail("window pick must wrap"); return }
                const original = ov.clients
                ov.clients = original.map(c => c.address === "0x2a" ? Object.assign({}, c, { workspace: { id: 1 } }) : c)
                if (ov.pickAddr || ov.pickedClient) { root.fail("moved window still picked"); return }
                press(Qt.Key_Delete)
                if (ov.keyWin || root.closedAddr) { root.fail("Delete should dismiss stale pick without closing"); return }
                ov.clients = original.map(c => c.address === "0x2a" ? Object.assign({}, c, { mapped: false }) : c)
                pick(Qt.Key_Right)
                if (ov.keyWin !== "0x2b") { root.fail("picked unmapped window"); return }
                testKeys.handleKey({ key: Qt.Key_Delete, modifiers: Qt.NoModifier, isAutoRepeat: true }, false)
                if (root.closedAddr || !ov.keyWin) { root.fail("repeat Delete should be ignored"); return }
                press(Qt.Key_Escape)
                if (ov.keyWin || !ov.open) { root.fail("Escape should only clear pick"); return }
                ov.clients = original
                // two quick Shift+Right presses go two cards on, even before Hyprland reports the first move
                ov.selectAt(0); ov.keyWin = "0x1a"
                const shove = key => testKeys.handleKey({ key, modifiers: Qt.ShiftModifier }, false)
                shove(Qt.Key_Right); shove(Qt.Key_Right)
                if (root.moves.join() !== "0x1a>2,0x1a>3") { root.fail("quick keyboard moves lost a step: " + root.moves); return }
                shove(Qt.Key_Up)
                if (root.moves[2] !== "0x1a>1") { root.fail("Shift+Up must move to the card above: " + root.moves); return }
                ov.keyWin = ""; ov.selectAt(1)
                // Reactive drag proxy check (drop target on ws 2 center)
                const r2 = ov.cardScreenRect(2)
                if (!r2) { root.fail("missing cardScreenRect(2)"); return }
                ov.grabWindow({ addr: "0x1a", cls: "kitty", title: "nvim" }, null, 100, 100, 1)
                ov.dragTo(r2.x + r2.w * 0.5, r2.y + r2.h * 0.5)
                if (ov.dragX <= 100 || ov.dropWs !== 2) {
                    root.fail("reactive drag failed: " + JSON.stringify({ dragX: ov.dragX, dropWs: ov.dropWs }))
                    return
                }
                if ("${dragShotPath}") {
                    dragShot.finish = finishDrag
                    dragShot.start()
                } else finishDrag()
                function finishDrag() {
                    ov.cancelDrag()
                    if (ov.dropWs !== -1 || ov.landing || ov.dragAddr !== "" || ov.dragX !== 0) {
                        root.fail("cancelDrag did not clear reactive drag fields")
                        return
                    }
                    if ("${selectedShotPath}") {
                        pick(Qt.Key_Right)
                        ov.grabToImage(r => { r.saveToFile("${selectedShotPath}"); ov.keyWin = ""; sOverview.start() })
                    } else sOverview.start()
                }
            }
        }
        Timer {
            id: sOverview; interval: 180
            onTriggered: {
                ov.selectAt(0)
                if ("${shotPath}") {
                    ov.grabToImage(r => { r.saveToFile("${shotPath}"); sSearch.start() })
                } else sSearch.start()
            }
        }
        Timer {
            id: sSearch; interval: 60
            onTriggered: {
                ov.query = "kit"
                if (!ov.searchActive || !ov.matchedWsMap[1] || ov.highlightedMatchWsId !== 1) {
                    root.fail("search spotlighting failed: " + JSON.stringify({ active: ov.searchActive, map: ov.matchedWsMap, hi: ov.highlightedMatchWsId }))
                    return
                }
                sSearchGrab.start()
            }
        }
        Timer {
            id: sSearchGrab; interval: 290
            onTriggered: {
                if ("${searchShotPath}") {
                    ov.grabToImage(r => { r.saveToFile("${searchShotPath}"); ov.query = ""; s1b.start() })
                } else { ov.query = ""; s1b.start() }
            }
        }
        Timer {
            id: s1b; interval: 50
            onTriggered: {
                ov.toggleEdit()
                if (!ov.editMode) { root.fail("edit mode failed"); return }
                sEditSettle.start()
            }
        }
        Timer {
            id: sEditSettle; interval: 460
            onTriggered: {
                if (ov.editP < 0.99 || ov.wsRailIn < 0.99) {
                    root.fail("edit choreography did not settle: " + JSON.stringify({ editP: ov.editP, wsRailIn: ov.wsRailIn }))
                    return
                }
                const c1 = ov.cardScreenRect(1)
                if (!c1 || Math.abs(c1.w / c1.h - 1920 / 1080) > 0.05) { root.fail("edit-mode card rect lost its aspect: " + JSON.stringify(c1)); return }
                if ("${editShotPath}") ov.grabToImage(r => { r.saveToFile("${editShotPath}"); sHud.start() })
                else sHud.start()
            }
        }
        Timer {
            id: sHud; interval: 1
            onTriggered: {
                ov.toggleHud()
                if (!ov.hudOpen || ov.editMode) { root.fail("hud mode failed"); return }
                ov.query = "kit"
                if (ov.matches.length < 2) { root.fail("search matches expected >= 2, got " + ov.matches.length); return }
                if (ShellState.set("geometry", "global.border", "none") !== "") { root.fail("borders off"); return }
                s2.start()
            }
        }
        Timer {
            id: s2; interval: 460
            onTriggered: {
                if (!ov.borderless || ov.hudP < 0.99) {
                    root.fail("borders off or hudP not settled: " + JSON.stringify({ borderless: ov.borderless, hudP: ov.hudP }))
                    return
                }
                if (testKeys.focusables(ov.hudRef).length < 9) { root.fail("HUD sliders, toggles, captures and transport must be in the Tab chain: " + testKeys.focusables(ov.hudRef).length); return }
                ov.query = ""
                if ("${borderlessShotPath}") {
                    ov.grabToImage(r => { r.saveToFile("${borderlessShotPath}"); ov.open = false; s3.start() })
                } else { ov.open = false; s3.start() }
            }
        }
        Timer {
            id: s3; interval: 420
            onTriggered: {
                if (ov.shown || ov.phase !== "idle" || ov.clock !== 0 || ov.closeP !== 0 || ov.hudOpen || ov.editMode || ov.query !== "") {
                    root.fail("transient state leaked after close: " + JSON.stringify({ shown: ov.shown, phase: ov.phase, clock: ov.clock, closeP: ov.closeP, hud: ov.hudOpen, edit: ov.editMode, q: ov.query }))
                    return
                }
                // Reduced motion instant/clean open+close smoke check
                ShellState.set("theme", "reducedMotion", true)
                ov.open = true
                if (!ov.shown || ov.prog !== 1 || ov.spineIn !== 1 || ov.unfold !== 1) {
                    root.fail("reducedMotion did not snap choreography cleanly")
                    return
                }
                ov.open = false
                sReducedClose.start()
            }
        }
        Timer {
            id: sReducedClose; interval: 220
            onTriggered: {
                if (ov.shown || ov.phase !== "idle") {
                    root.fail("reducedMotion did not close cleanly: " + ov.phase)
                    return
                }
                ShellState.set("theme", "reducedMotion", false)
                ov.open = true
                sRest.start()
            }
        }
        // Left alone, the ink and the silk must stop drawing (they used to cost half a processor core for as long as the
        // overview was open), and must start again when something changes.
        Timer {
            id: sRest; interval: 6500
            readonly property var ink: ov.children.find(c => c._resting !== undefined)
            readonly property var silk: ov.children.find(c => c._rest !== undefined)
            onTriggered: {
                if (!ink || !silk) { root.fail("no ink layer or silk backdrop found"); return }
                if (!ink._resting || !silk._rest) { root.fail("the open overview must rest: ink " + ink._resting + ", silk " + silk._rest); return }
                ov.selectAt(2)
                sWake.start()
            }
        }
        Timer {
            id: sWake; interval: 120
            onTriggered: {
                if (sRest.ink._resting) { root.fail("selecting a card must wake the ink"); return }
                ov.activeId = 2
                if (sRest.silk._rest) { root.fail("a workspace switch must wake the silk"); return }
                console.log("CHECK_OK canvas-overview")
                Qt.quit()
            }
        }
    }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: rt, XDG_STATE_HOME: st, HOME: dir })
    delete env.WAYLAND_DISPLAY; delete env.DBUS_SESSION_BUS_ADDRESS; delete env.HYPRLAND_INSTANCE_SIGNATURE
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 25000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !isNoDesktopWarning(l) && !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks|brightnessctl)/.test(l)
        && /(WARN|ERROR).*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|ERROR|WARN scene:/i.test(l))
    ok("offscreen quickshell runtime exits 0 with CHECK_OK and zero warnings",
        res.status === 0 && out.includes("CHECK_OK canvas-overview") && !out.includes("CHECK_FAIL") && bad.length === 0,
        { status: res.status, bad, tail: out.split("\n").slice(-20) })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(`canvas-overview-check: ${pass}/${pass} checks passed`)
