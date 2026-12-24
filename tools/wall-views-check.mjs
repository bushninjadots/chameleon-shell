#!/usr/bin/env node
// wall-views-check — validates WallViewSchema, WallViewLayout (all 6 wall modes, 4 hex shapes, 5 curves,
// stable pool slot recycling), StateValidator enums, static hygiene, and offscreen QML rendering.
import assert from "node:assert/strict"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { validatorSource } from "./validator-source.mjs"
import { hasProgram, skip } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let pass = 0
function ok(name, cond, detail) {
    assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
    pass++
}

const stripQs = s => s.replace(/^\.(pragma|import)\s+.*$/gm, "")

// 1. Load WallViewSchema + WallViewLayout
const W = {}, L = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "modules/wallpaper/views/WallViewSchema.js"), "utf8"))
    + "\n;Object.assign(W, { MODES, DEFAULTS, CONTROLS, PREMADES, clamp, mergeConfig, defaultFor, importSkwdConfig, wrapIndex, premadeActive, MODE_META })",
    { W, Math, String, Number, Array, Object, Boolean, isFinite, isNaN }
)
vm.runInNewContext(
    stripQs(readFileSync(join(root, "modules/wallpaper/views/WallViewLayout.js"), "utf8"))
    + "\n;Object.assign(L, { toPoolSlots, slicesLayout, depthLayout, hexLayout, wallLayout, sandyLayout, handLayout, buildCollections })",
    { WVS: W, L, Math, String, Number, Array, Object, Boolean, isFinite, isNaN }
)

ok("wrapIndex wraps negative and overflowing indices", W.wrapIndex(-1, 5) === 4 && W.wrapIndex(7, 5) === 2)
ok("all 8 modes and 10 premades present", W.MODES.length === 8 && W.PREMADES.length === 10)

// Fractional scroll slot stability check (same dataIdx stays pinned to same pool slot)
const dp0 = L.toPoolSlots(L.depthLayout(50, 4.0, 1280, 560, W.DEFAULTS.depth), 17)
const dp1 = L.toPoolSlots(L.depthLayout(50, 4.35, 1280, 560, W.DEFAULTS.depth), 17)
const slotFor4At0 = dp0.findIndex(s => s && s.dataIdx === 4)
const slotFor4At1 = dp1.findIndex(s => s && s.dataIdx === 4)
ok("toPoolSlots preserves pool index across fractional scroll", slotFor4At0 >= 0 && slotFor4At0 === slotFor4At1)

for (const [name, fn] of [["slices", L.slicesLayout], ["depth", L.depthLayout], ["sandy", L.sandyLayout], ["hand", L.handLayout]]) {
    for (const n of [1, 2, 3, 6]) for (const pos of [0, 0.4, 1, 1.5]) {
        const ids = fn(n, pos, 1280, 560, W.DEFAULTS[name]).map(x => x.dataIdx)
        ok(`${name} shows each of ${n} pictures once at ${pos}`, new Set(ids).size === ids.length && ids.length === n, ids)
    }
}
const flat = L.sandyLayout(40, 5, 1280, 560, Object.assign({}, W.DEFAULTS.sandy, { arc: 0, twist: 0 }))
ok("a slider at 0 means 0, not the default", new Set(flat.map(x => x.y)).size === 1 && flat.every(x => x.skewPx === 0))
ok("every mode has a name and a hint", W.MODES.every(m => W.MODE_META[m].label && W.MODE_META[m].hint))
const compact = W.PREMADES.find(p => p.id === "compact-hex")
ok("only the ready-made look in use is marked", !W.premadeActive(compact, "hex", W.mergeConfig(null))
    && W.premadeActive(compact, "hex", W.mergeConfig({ hex: compact.values })) && !W.premadeActive(compact, "wall", W.mergeConfig({ hex: compact.values })))
ok("a missing Skwd-wall config is reported, not imported", W.importSkwdConfig({}).found === false && W.importSkwdConfig(null).found === false)

// All 4 geometric shapes & 5 curves in hexLayout
for (const hexShape of ["hexagon", "diamond", "rhombus", "triangle"]) {
    const items = L.hexLayout(40, 0, 0.25, 1280, 560, Object.assign({}, W.DEFAULTS.hex, { hexShape }), 640, 280, true)
    ok(`hexLayout ${hexShape} produces shaped cells`, items.length > 0 && items.every(it => it.shapeKind >= 2))
}
for (const curve of ["flat", "arc", "wave", "s", "cylinder"]) {
    const items = L.hexLayout(40, 0, 0, 1280, 560, Object.assign({}, W.DEFAULTS.hex, { curve }), 0, 0, false)
    ok(`hexLayout curve=${curve} renders`, items.length > 0 && isFinite(items[0].rotY))
}

// All 6 wall modes in wallLayout
for (const gridLayout of ["uniform", "brick", "masonry", "justified", "editorial", "cylinder"]) {
    const items = L.wallLayout(40, 0, 0.3, 1280, 560, Object.assign({}, W.DEFAULTS.wall, { gridLayout }))
    ok(`wallLayout gridLayout=${gridLayout} renders cleanly`, items.length > 0 && items.every(it => it.w > 20 && it.h > 20))
}

// Hand cut angles
const handSlant = L.handLayout(40, 2, 1280, 560, Object.assign({}, W.DEFAULTS.hand, { handCut: "steep" }))
ok("handLayout steep cut uses skew blade shape", handSlant.every(it => it.shapeKind === 3 && it.skewPx === 28))

const mockItems = [
    { path: "/w/Mountains/a.jpg", title: "A", thumb: "", isRemote: false },
    { path: "/w/Mountains/b.jpg", title: "B", thumb: "", isRemote: false },
    { path: "/w/Forest/c.jpg", title: "C", thumb: "", isRemote: false },
    { path: "/w/top.jpg", title: "Top", thumb: "", isRemote: false }
]
const colFolder = L.buildCollections(mockItems, ["/w/Forest/c.jpg"], "folder", "/w", {})
ok("buildCollections puts Starred first and groups subfolders", colFolder[0].id === "★ Starred" && colFolder.some(c => c.id === "Mountains" && c.count === 2))

const parsedSkwd = W.importSkwdConfig({
    pickerLayouts: { outputs: { eDP: { values: {
        "components.wallpaperSelector.displayMode": "wall",
        "components.wallpaperSelector.gridLayout": "editorial",
        "components.wallpaperSelector.hexShape": "diamond",
        "components.wallpaperSelector.handCut": "slant"
    } } } }
})
ok("a real Skwd-wall config is found", parsedSkwd.found === true)
ok("importSkwdConfig maps gridLayout, hexShape, and handCut", parsedSkwd.activeMode === "wall" && parsedSkwd.cfg.wall.gridLayout === "editorial" && parsedSkwd.cfg.hex.hexShape === "diamond" && parsedSkwd.cfg.hand.handCut === "slant")

// 2. StateValidator wallView checks
const SV = {}
vm.runInNewContext(
    stripQs(validatorSource()) + "\n;Object.assign(SV, { checkValue })",
    { SV, Math, String, Number, Array, Object, Boolean }
)
for (const m of W.MODES) ok(`StateValidator accepts wallView=${m}`, !SV.checkValue("layout", "wallView", m))

// 3. Offscreen InkplateStage smoke test cycling views + sub-layouts + ScrollSpring
if (!hasProgram("magick")) skip("offscreen stage: needs ImageMagick 7 (magick), which is not installed; the other cases passed")
const shotDir = process.env.WALL_VIEWS_SHOT_DIR || ""
const dir = mkdtempSync(join(tmpdir(), "wall-views-check-"))
try {
    const shellDir = join(dir, "shell"), wallDir = join(dir, "Pictures/Wallpapers"), rt = join(dir, "rt"), st = join(dir, "st")
    mkdirSync(join(wallDir, "Mountains"), { recursive: true })
    mkdirSync(join(wallDir, "Forest"), { recursive: true })
    mkdirSync(shellDir, { recursive: true }); mkdirSync(rt, { recursive: true }); mkdirSync(st, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))

    const colors = [
        ["Mountains/alpine.png", "#1b2638", "#f08c65", "#10141c"],
        ["Mountains/ridge.png", "#23253b", "#ff4d29", "#0f1018"],
        ["Mountains/peak.png", "#16242b", "#48b1bf", "#0a1114"],
        ["Forest/cedar.png", "#14261c", "#b8ff2c", "#0c140f"],
        ["Forest/moss.png", "#1d2818", "#d9913b", "#11160d"],
        ["dawn.png", "#2b192e", "#ffb800", "#120c14"],
        ["tide.png", "#121d2f", "#5ec2ff", "#090f18"],
        ["ember.png", "#2e1414", "#ff6847", "#140909"]
    ]
    for (const [rel, c1, c2, c3] of colors) {
        spawnSync("magick", ["-size", "360x220", `gradient:${c1}-${c2}`, "-fill", c3, "-draw", "circle 180,110 180,55", join(wallDir, rel)])
    }

    const snapCalls = shotDir ? `
    function snap(name, next) {
        Qt.callLater(() => stage.grabToImage(r => { r.saveToFile("${shotDir}/wall-view-" + name + ".png"); next() }))
    }` : `function snap(name, next) { next() }`

    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.wallpaper

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    FloatingWindow {
        id: win
        implicitWidth: 1280
        implicitHeight: 760
        visible: true
        InkplateStage { id: stage; anchors.fill: parent; onDismissRequested: {} }
        ${snapCalls}
        property var cases: [
            { m: "slices", k: "", v: null, d: false },
            { m: "depth", k: "", v: null, d: true },
            { m: "hex", k: "hexShape", v: "diamond", d: false },
            { m: "hex", k: "hexShape", v: "triangle", d: false },
            { m: "wall", k: "gridLayout", v: "editorial", d: false },
            { m: "wall", k: "gridLayout", v: "cylinder", d: false },
            { m: "sandy", k: "", v: null, d: false },
            { m: "hand", k: "handCut", v: "slant", d: false },
            { m: "collection", k: "", v: null, d: false }
        ]
        property int stepIdx: -1
        function advance() {
            stepIdx++
            if (stepIdx >= cases.length) {
                stage.settingsOpen = false
                stage.selectIndex(4, 1)
                stage.setViewMode("darkroom")
                settleEnd.restart()
                return
            }
            const c = cases[stepIdx]
            if (c.k) stage.updateViewSetting(c.m, c.k, c.v)
            stage.setViewMode(c.m)
            stage.settingsOpen = c.d
            settleView.restart()
        }
        Timer {
            id: settleEnd; interval: 500
            onTriggered: {
                if (stage.curIdx !== 4) { root.fail("the pick was lost on a view change: " + stage.curIdx); return }
                stage.showStars = true
                if (stage.filteredList.length !== 0) { root.fail("Starred with no stars must be empty"); return }
                stage.showStars = false; stage.searchQuery = "tide"
                stage.setViewMode("slices")
                if (stage.activeHeader.searchField.text !== "tide") { root.fail("the new header lost the search"); return }
                console.log("CHECK_OK wall-views"); Qt.quit()
            }
        }
        Timer { id: tBoot; interval: 350; running: true; onTriggered: { WallpaperService.scan(false); tPoll.start() } }
        Timer { id: tPoll; interval: 180; repeat: true; onTriggered: { if (WallpaperService.files.length >= 8) { tPoll.stop(); win.advance() } } }
        Timer { id: settleView; interval: 280; onTriggered: { const c = win.cases[win.stepIdx]; win.snap(c.m + (c.v ? "-" + c.v : ""), () => win.advance()) } }
    }
}
`)

    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: rt, XDG_STATE_HOME: st, HOME: dir })
    delete env.WAYLAND_DISPLAY; delete env.DBUS_SESSION_BUS_ADDRESS; delete env.HYPRLAND_INSTANCE_SIGNATURE
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 28000 })
    const outLog = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = outLog.split("\n").filter(l =>
        !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks|brightnessctl|thumbs)/.test(l)
        && /(WARN|ERROR).*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|WARN scene:/i.test(l)
    )
    ok("offscreen all views, sub-layouts & ScrollSpring render cleanly",
        res.status === 0 && outLog.includes("CHECK_OK wall-views") && !outLog.includes("CHECK_FAIL") && bad.length === 0,
        { status: res.status, bad, tail: outLog.split("\n").slice(-20) })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(`wall-views-check: ${pass}/${pass} checks passed`)
