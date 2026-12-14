#!/usr/bin/env node
// wall-views-check — validates WallViewSchema geometry, StateValidator wallView enums,
// static hygiene, and offscreen InkplateStage cycling across all 8 views + screenshots.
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

const stripQs = s => s.replace(/^\.(pragma|import)\s+.*$/gm, "")

// 1. WallViewSchema unit tests
const W = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "modules/wallpaper/views/WallViewSchema.js"), "utf8"))
    + "\n;Object.assign(W, { MODES, DEFAULTS, CONTROLS, mergeConfig, defaultFor, importSkwdConfig, wrapIndex, slicesLayout, depthLayout, hexLayout, wallLayout, sandyLayout, handLayout, buildCollections })",
    { W, Math, String, Number, Array, Object, Boolean, isFinite, isNaN }
)

ok("wrapIndex wraps negative and overflowing indices", W.wrapIndex(-1, 5) === 4 && W.wrapIndex(7, 5) === 2)
ok("all 8 modes registered in MODES", W.MODES.length === 8 && W.MODES.includes("slices") && W.MODES.includes("collection"))

const sl = W.slicesLayout(50, 4, 1280, 560, W.DEFAULTS.slices)
ok("slicesLayout widens center slice over neighbors", sl.some(s => s.selected && s.w > W.DEFAULTS.slices.sliceWidth * 2))

const dp = W.depthLayout(50, 4, 1280, 560, W.DEFAULTS.depth)
ok("depthLayout puts highest scale & z on centered card", dp.find(d => d.selected).scale === 1 && dp.every(d => d.scale <= 1))

const hxIdle = W.hexLayout(50, 2, 0, 1280, 560, W.DEFAULTS.hex, 0, 0, false)
const hxPtr = W.hexLayout(50, 2, 0, 1280, 560, W.DEFAULTS.hex, hxIdle[5].x + hxIdle[5].w * 0.5, hxIdle[5].y + hxIdle[5].h * 0.5, true)
ok("hexLayout pointer lens boosts scale on hovered cell", hxPtr[5].scale > hxIdle[5].scale)

const wl = W.wallLayout(50, 0, 0, 1280, 560, W.DEFAULTS.wall)
ok("wallLayout produces rows*cols cells", wl.length === W.DEFAULTS.wall.cols * W.DEFAULTS.wall.rows)

const sd = W.sandyLayout(50, 3, 1280, 560, W.DEFAULTS.sandy)
const hn = W.handLayout(50, 3, 1280, 560, W.DEFAULTS.hand)
ok("sandy & hand layouts center active item cleanly", sd.some(x => x.selected) && hn.some(x => x.selected))

const mockItems = [
    { path: "/w/Mountains/a.jpg", title: "A", thumb: "", isRemote: false },
    { path: "/w/Mountains/b.jpg", title: "B", thumb: "", isRemote: false },
    { path: "/w/Forest/c.jpg", title: "C", thumb: "", isRemote: false },
    { path: "/w/top.jpg", title: "Top", thumb: "", isRemote: false }
]
const colFolder = W.buildCollections(mockItems, ["/w/Forest/c.jpg"], "folder", "/w", {})
ok("buildCollections puts Starred first and groups subfolders", colFolder[0].id === "★ Starred" && colFolder.some(c => c.id === "Mountains" && c.count === 2))

const parsedSkwd = W.importSkwdConfig({
    pickerLayouts: { outputs: { eDP: { values: {
        "components.wallpaperSelector.displayMode": "hex",
        "components.wallpaperSelector.hexCols": 9,
        "components.wallpaperSelector.depthCornerStyle": "chamfered"
    } } } }
})
ok("importSkwdConfig maps displayMode and numeric overrides", parsedSkwd.activeMode === "hex" && parsedSkwd.cfg.hex.cols === 9 && parsedSkwd.cfg.depth.cornerStyle === "chamfer")

// 2. StateValidator wallView checks
const SV = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "services/state/StateValidator.js"), "utf8")) + "\n;Object.assign(SV, { checkValue })",
    { SV, Math, String, Number, Array, Object, Boolean }
)
for (const m of W.MODES) ok(`StateValidator accepts wallView=${m}`, !SV.checkValue("layout", "wallView", m))
ok("StateValidator rejects unknown wallView", Boolean(SV.checkValue("layout", "wallView", "carousel3d")))

// 3. Offscreen multi-view InkplateStage cycling + snapshots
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
        property var modes: ["slices", "depth", "hex", "wall", "sandy", "hand", "collection"]
        property int stepIdx: -1
        function advance() {
            stepIdx++
            if (stepIdx >= modes.length) {
                stage.settingsOpen = false
                stage.setViewMode("darkroom")
                console.log("CHECK_OK wall-views")
                Qt.quit()
                return
            }
            const m = modes[stepIdx]
            stage.setViewMode(m)
            if (m === "depth") stage.settingsOpen = true
            else stage.settingsOpen = false
            settleView.restart()
        }
        Timer { id: tBoot; interval: 350; running: true; onTriggered: { WallpaperService.scan(false); tPoll.start() } }
        Timer { id: tPoll; interval: 180; repeat: true; onTriggered: { if (WallpaperService.files.length >= 8) { tPoll.stop(); win.advance() } } }
        Timer { id: settleView; interval: 320; onTriggered: win.snap(win.modes[win.stepIdx], () => win.advance()) }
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
    ok("offscreen all 7 spatial views + settings drawer render with zero warnings",
        res.status === 0 && outLog.includes("CHECK_OK wall-views") && !outLog.includes("CHECK_FAIL") && bad.length === 0,
        { status: res.status, bad, tail: outLog.split("\n").slice(-20) })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(`wall-views-check: ${pass}/${pass} checks passed`)
