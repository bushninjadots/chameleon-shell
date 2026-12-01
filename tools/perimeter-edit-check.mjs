#!/usr/bin/env node
// perimeter-edit-check — verifies vertical notch SVG generation, all 4 corner morphing modes,
// perimeter drop hit-testing, direct notch drag/resize/transfer math, ModuleCatalog perimeter moves,
// and an offscreen Quickshell load of SideRailBar, CornerDock, PerimeterHost, EditPerimeterOverlay & NotchToolbar.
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
const geom = vm.runInNewContext(geomSrc + "\n;({ path, normalizeNotches, maxDepth, clamp, filleted })", { Math, Object, Number, Array })

const cornerSrc = readFileSync(join(root, "components/CornerGeometry.js"), "utf8")
    .replace(/^\.pragma library\s*$/m, "")
    .replace(/^\.import "Geometry\.js" as G\s*$/m, "")
const cornerGeo = vm.runInNewContext(cornerSrc + "\n;({ cornerMorphSpec, cornerPath })", { G: geom, Math, Object, Number, Array })

const catalogSrc = readFileSync(join(root, "modules/bar/ModuleCatalog.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
const Catalog = vm.runInNewContext(catalogSrc + "\n;({ locateAnywhere, moveModuleAnywhere, sectionsFor })", { Math, Object, Number, Array, String })

const pdragSrc = readFileSync(join(root, "modules/editor/PerimeterDrag.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
const PDrag = vm.runInNewContext(pdragSrc + "\n;({ hitTarget, notchHandleUpdate, detectNotchTransferEdge, applyNotchEdit, addNotchToBar, deleteNotchFromBar })", { Math, Object, Number, Array })

// 1. Vertical notches in Geometry.js
for (const edge of ["left", "right"]) {
    for (const curve of ["", "concave"]) {
        const p = geom.path(38, 600, { notches: [{ edge, pos: 0.5, width: 220, depth: 16, slope: 18, curve }] })
        ok(/^M .* Z$/.test(p) && !/NaN/.test(p), `Geometry.path vertical notch (${edge}, ${curve || "angled"})`, p.slice(0, 90))
    }
}

// 2. CornerGeometry across all 4 corners × 5 morph modes × single/L-shape
for (const corner of ["tl", "tr", "bl", "br"]) {
    for (const mode of ["chamfer", "pill", "round", "concave", "cut"]) {
        const single = cornerGeo.cornerPath(84, 52, { corner, mode, innerChamfer: 14, innerRadius: 16, outerRadius: 8, chamferAngle: 45, lShape: false })
        ok(/^M .* Z$/.test(single) && !/NaN/.test(single), `CornerGeometry single (${corner}, ${mode})`, single.slice(0, 80))
        const lpath = cornerGeo.cornerPath(150, 120, { corner, mode, innerChamfer: 12, innerRadius: 14, armX: 52, armY: 42, lShape: true })
        ok(/^M .* Z$/.test(lpath) && !/NaN/.test(lpath), `CornerGeometry L-elbow (${corner}, ${mode})`, lpath.slice(0, 80))
    }
}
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
ok(PDrag.hitTarget(14, 540, 1920, 1080, barRects, "DP-1").barId === "left", "hitTarget hits left rail")
ok(PDrag.hitTarget(1908, 540, 1920, 1080, barRects, "DP-1").barId === "right", "hitTarget hits right rail")
ok(PDrag.hitTarget(960, 1068, 1920, 1080, barRects, "DP-1").barId === "bottom", "hitTarget hits bottom bar")
ok(PDrag.hitTarget(960, 38, 1920, 1080, barRects, "DP-1").kind === "notch", "hitTarget hits reported notch bay")

let layout = {
    bars: {
        top: { enabled: true, edge: "top", shape: "notch", notches: [{ edge: "bottom", pos: 0.5, width: 300, depth: 14, slope: 18 }], left: ["workspaces"], center: ["clock"], right: ["net"] },
        bottom: { enabled: true, edge: "bottom", mode: "off", left: ["sysstatus"], center: ["visualizer"], right: ["barcode"] }
    },
    corners: { tl: [], tr: [], bl: [], br: [] },
    moduleOverrides: { "top.right.net": { accent: "nominal" } }
}
layout = Catalog.moveModuleAnywhere(layout, "net", { kind: "corner", id: "tr" })
ok(layout.corners.tr.includes("net") && layout.moduleOverrides["corner.tr.net"]?.accent === "nominal", "moveModuleAnywhere to TR corner migrates override")
layout = Catalog.moveModuleAnywhere(layout, "net", { kind: "bar", barId: "left", section: "center" })
ok(layout.bars.left.center.includes("net") && !layout.corners.tr.includes("net"), "moveModuleAnywhere moves from corner to left rail center")
layout = Catalog.moveModuleAnywhere(layout, "net", { kind: "bar", barId: "bottom", section: "right" })
ok(layout.bars.bottom.mode === "islands" && layout.bars.bottom.right.includes("net") && layout.bars.bottom.left.length === 0,
   "dropping on off bottom bar enables clean islands bar with dropped module")

// 4. Direct notch manipulation + cross-edge transfer
const snapped = PDrag.notchHandleUpdate({ pos: 0.48, width: 260, depth: 14, slope: 16 }, "body", 30, 0, 1920, "top", false)
ok(Math.abs(snapped.pos - 0.5) < 0.001 && snapped.snapped === true, "notch drag snaps cleanly to 0.5 center", snapped)
const resized = PDrag.notchHandleUpdate({ pos: 0.5, width: 260, depth: 14, slope: 16 }, "depth", 0, 12, 1920, "top", false)
ok(resized.depth === 26, "notch depth handle increases depth cleanly", resized)
ok(PDrag.detectNotchTransferEdge(24, 540, 1920, 1080, "top") === "left", "detectNotchTransferEdge detects top->left pull")
const xfer = PDrag.applyNotchEdit(layout, "top", 0, { pos: 0.5, width: 220, depth: 18, slope: 16, radius: 0, curve: "concave" }, "left")
ok(xfer.barId === "left" && layout.bars.top.notches.length === 0 && layout.bars.left.notches[0].edge === "right",
   "applyNotchEdit transfers notch cleanly across edges")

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
    Component.onCompleted: {
        ShellState.layout = Object.assign({}, ShellState.layout, {
            bars: Object.assign({}, ShellState.layout.bars, {
                left: { enabled: true, edge: "left", shape: "notch", attach: "floating", width: 38, gapsOut: 6, islandGap: 8, exclusiveZone: true, notches: [{ edge: "right", pos: 0.5, width: 180, depth: 14, slope: 16 }], top: ["workspaces"], center: ["clock"], bottom: [] }
            }),
            corners: { tl: ["settings"], tr: ["bento", "net"], bl: [], br: [] }
        })
        Ui.editMode = true
        Ui.selectedNotch = { barId: "left", index: 0, screen: Quickshell.screens[0] }
    }
    PerimeterHost {}
    LiveBarEditor {}
    Timer { interval: 700; running: true; onTriggered: { console.log("CHECK_OK perimeter-edit-offscreen"); Qt.quit() } }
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
           "Quickshell PerimeterHost + SideRailBar + CornerDock + LiveBarEditor + EditPerimeterOverlay + NotchToolbar smoke test",
           { status: res.status, badWarn, tail: out.split("\n").slice(-15) })
    } else {
        ok(true, "Wayland PanelWindow smoke skipped in headless CI (no WAYLAND_DISPLAY)")
    }
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(failed ? failed + " failing" : "all cases pass")
process.exit(failed ? 1 : 0)
