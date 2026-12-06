#!/usr/bin/env node
// canvas-overview-check — verifies modules/overview/canvas/ (CanvasMath pure math + offscreen QML runtime
// across Neon Noir canvas, Edit mode, HUD open, Search filter, Faultline preset, and transient state reset).
import assert from "node:assert/strict"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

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
    + "\n;Object.assign(M, { clamp, lerp, smooth, backOut, orbitPose, openingPose, pad2, workspaceList, flankSlots, editRowSlots, bounds, fitZoom, screenToWorld, worldToScreen, zoomAt, dropLayout, filterMatches })",
    { M, Math, String, Number, Array, Object, isFinite }
)

const wl = M.workspaceList([{ id: 3, name: "comms" }, { id: 1, name: "code" }], 2)
ok("workspaceList sorts, injects active empty ws, appends +NEW",
    wl.length === 4 && wl[0].id === 1 && wl[1].id === 2 && wl[2].id === 3 && wl[3].id === 4 && wl[3].isNew === true, wl)

const fl = M.flankSlots(wl, 320, 180)
ok("flankSlots places real cards left/right and +NEW on right",
    fl.length === 4 && fl[0].x < 0 && fl[1].x > 0 && fl[3].isNew === true && fl[3].x > fl[1].x, fl)

const er = M.editRowSlots(wl, 240, 135, 18)
ok("editRowSlots arranges cards horizontally at single y",
    er.length === 4 && er.every(s => s.y === er[0].y) && er[0].x < er[1].x && er[2].x < er[3].x, er)

ok("backOut settles cleanly at 0 and 1",
    Math.abs(M.backOut(0, 1.15)) < 1e-6 && Math.abs(M.backOut(1, 1.15) - 1) < 1e-6 && M.backOut(0.7, 1.15) > 0.9)

const pOrbit = M.orbitPose(0, 4, 0.25, 350, 0.65)
ok("orbitPose computes bounded 3D depth, scale, and face angle",
    pOrbit.scale >= 0.64 && pOrbit.scale <= 1.0 && pOrbit.depth >= -1 && pOrbit.depth <= 1 && isFinite(pOrbit.face), pOrbit)

const opStartAct = M.openingPose(0, 4, 0, fl[0], true, 320, 180)
const opStartInact = M.openingPose(1, 4, 0, fl[1], false, 320, 180)
const opMid = M.openingPose(1, 4, 0.45, fl[1], false, 320, 180)
const opEnd = M.openingPose(1, 4, 1, fl[1], false, 320, 180)
ok("openingPose starts active centered (t=0), orbits mid-flight (t=0.45), and lands on exact slot (t=1)",
    Math.abs(opStartAct.x) < 1e-6 && Math.abs(opStartAct.y) < 1e-6 && opStartAct.scale === 1 && opStartAct.face === 0 && opStartAct.opacity === 1
    && opStartInact.opacity === 0
    && opMid.opacity > 0.9 && Math.abs(opMid.face) > 1
    && Math.abs(opEnd.x - (fl[1].x + fl[1].w * 0.5)) < 1e-6
    && Math.abs(opEnd.y - (fl[1].y + fl[1].h * 0.5)) < 1e-6
    && Math.abs(opEnd.scale - 1) < 1e-6
    && Math.abs(opEnd.face) < 1e-6 && opEnd.opacity === 1,
    { opStartAct, opMid, opEnd })

const cam0 = { x: 10, y: -20, z: 1.0 }
const pBefore = M.screenToWorld(cam0, 960, 540, 1920, 1080)
const cam1 = M.zoomAt(cam0, 1.5, 960, 540, 1920, 1080)
const pAfter = M.screenToWorld(cam1, 960, 540, 1920, 1080)
ok("zoomAt preserves world point under cursor",
    Math.abs(pBefore.x - pAfter.x) < 0.01 && Math.abs(pBefore.y - pAfter.y) < 0.01 && Math.abs(cam1.z - 1.5) < 0.01)

const origWin = [{ x: 10, y: 10, w: 100, h: 80 }]
const splitDL = M.dropLayout(origWin, { x: 0, y: 0, w: 300, h: 170 }, "split", 6)
const stackDL = M.dropLayout(origWin, { x: 0, y: 0, w: 300, h: 170 }, "stack", 6)
const floatDL = M.dropLayout(origWin, { x: 0, y: 0, w: 300, h: 170 }, "float", 6)
ok("dropLayout computes split/stack/float without mutating inputs",
    splitDL.slot.x > splitDL.rects[0].x && stackDL.slot.y > stackDL.rects[0].y
    && floatDL.slot.w < 300 && origWin[0].x === 10 && origWin[0].w === 100)

const hits = M.filterMatches(
    wl,
    [{ address: "0x1", class: "kitty", title: "nvim", workspace: { id: 1 }, focusHistoryID: 1 }],
    [{ id: "zen.desktop", name: "Zen Browser", comment: "Web browser" }],
    "kit",
    "ALL"
)
ok("filterMatches finds window hits cleanly", hits.length === 1 && hits[0].kind === "win" && hits[0].wsId === 1, hits)
ok("filterMatches CMD tab returns canvas commands", M.filterMatches(wl, [], [], "", "CMD").some(r => r.cmdId === "edit"))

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

// 2. Policy check: no hardcoded hex or literal font.pixelSize inside modules/overview/canvas/*.qml
for (const name of ["CanvasSurface.qml", "CanvasSearchBar.qml", "CanvasSpine.qml", "CanvasCard.qml", "CanvasHud.qml", "CanvasDragLayer.qml", "CanvasOverview.qml"]) {
    const src = readFileSync(join(root, "modules/overview/canvas", name), "utf8")
    ok(name + " avoids hardcoded hex or literal font.pixelSize",
        !/#[0-9A-Fa-f]{3,8}|font\.pixelSize:\s*[0-9]+/.test(src))
}

// 3. Offscreen Quickshell QML compile + visual runtime check
const dir = mkdtempSync(join(tmpdir(), "canvas-ov-check-"))
const midShotPath = process.env.CANVAS_MID_SHOT || ""
const shotPath = process.env.CANVAS_SHOT || ""
const searchShotPath = process.env.CANVAS_SEARCH_SHOT || ""
const faultShotPath = process.env.CANVAS_FAULTLINE_SHOT || ""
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
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.exit(1) }
    FloatingWindow {
        implicitWidth: 1600; implicitHeight: 900; visible: true
        CanvasOverview {
            id: ov
            anchors.fill: parent
            open: false
            live: true
            activeId: 1
            focusedAddress: "0x1a"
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
            id: sMid; interval: 260
            onTriggered: {
                ov.grabToImage(r => { r.saveToFile("${midShotPath}"); s1.start() })
            }
        }
        Timer {
            id: s1; interval: 800
            onTriggered: {
                if (!ov.shown || ov.phase !== "canvas" || ov.prog < 0.99 || ov.unfold < 0.99) {
                    root.fail("did not settle cleanly: " + JSON.stringify({ phase: ov.phase, prog: ov.prog, unfold: ov.unfold }))
                    return
                }
                if (ov.showMediaPlate) {
                    root.fail("showMediaPlate should stay false when no MPRIS player is active")
                    return
                }
                // Reactive drag proxy check (drop target on ws 2 center)
                const r2 = ov.cardScreenRect(2)
                if (!r2) { root.fail("missing cardScreenRect(2)"); return }
                ov.grabWindow({ addr: "0x1a", cls: "kitty", title: "nvim" }, null, 100, 100, 1)
                ov.dragTo(r2.x + r2.w * 0.5, r2.y + r2.h * 0.5)
                if (ov.dragX <= 100 || ov.dropWs !== 2) {
                    root.fail("reactive drag failed: " + JSON.stringify({ dragX: ov.dragX, dropWs: ov.dropWs }))
                    return
                }
                ov.cancelDrag()
                if (ov.dropWs !== -1 || ov.dragAddr !== "" || ov.dragX !== 0) {
                    root.fail("cancelDrag did not clear reactive drag fields")
                    return
                }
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
            id: sSearchGrab; interval: 200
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
                ov.toggleHud()
                if (!ov.hudOpen || ov.editMode) { root.fail("hud mode failed"); return }
                ov.query = "kit"
                if (ov.matches.length < 2) { root.fail("search matches expected >= 2, got " + ov.matches.length); return }
                if (ShellState.applyPreset("faultline") !== "OK") { root.fail("apply faultline"); return }
                s2.start()
            }
        }
        Timer {
            id: s2; interval: 460
            onTriggered: {
                if (!ov.faultline || ov.hudP < 0.99) {
                    root.fail("faultline or hudP not settled: " + JSON.stringify({ faultline: ov.faultline, hudP: ov.hudP }))
                    return
                }
                ov.query = ""
                if ("${faultShotPath}") {
                    ov.grabToImage(r => { r.saveToFile("${faultShotPath}"); ov.open = false; s3.start() })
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
    const bad = out.split("\n").filter(l => !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks|brightnessctl)/.test(l)
        && /(WARN|ERROR).*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|ERROR|WARN scene:/i.test(l))
    ok("offscreen quickshell runtime exits 0 with CHECK_OK and zero warnings",
        res.status === 0 && out.includes("CHECK_OK canvas-overview") && !out.includes("CHECK_FAIL") && bad.length === 0,
        { status: res.status, bad, tail: out.split("\n").slice(-20) })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(`canvas-overview-check: ${pass}/${pass} checks passed`)
