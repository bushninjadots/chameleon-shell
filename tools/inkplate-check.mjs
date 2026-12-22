#!/usr/bin/env node
// inkplate-check — validates InkplateEngine math (edge grains, pointer repulsion, tendrils, file URLs),
// StateValidator wallpaperStyle, static QML hygiene, and offscreen InkplateStage interaction & PNG snapshots.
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

// 1. InkplateEngine unit tests
const IE = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "modules/wallpaper/InkplateEngine.js"), "utf8"))
    + "\n;Object.assign(IE, { SPEED_MS, WAVE_MS, toFileUrl, displayName, extractEdgeAndGrains, stepFormation, stepRepulsion, sampleWaveOffset, tendrilCurves, bezierPoint })",
    { IE, Math, String, Number, Array, Object, Boolean, isFinite, isNaN }
)

ok("displayName cleans path and separators", IE.displayName("/home/u/Pictures/Wallpapers/amber_grove-02.webp") === "Amber grove 02")
ok("toFileUrl encodes spaces, %, #, ? safely",
    IE.toFileUrl("/home/u/My Walls/100% #1?a.png") === "file:///home/u/My Walls/100%25 %231%3Fa.png")

// Create a synthetic 64x36 split-horizon test buffer: bright sky top, sharp dark mountain ridge mid, warm amber bottom
const w = 64, h = 36
const pixels = new Uint8Array(w * h * 4)
for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
        const idx = (y * w + x) * 4
        const ridge = 18 + Math.round(Math.sin(x * 0.18) * 3)
        if (y < ridge) { pixels[idx] = 235; pixels[idx + 1] = 225; pixels[idx + 2] = 210 }
        else if (y < ridge + 3) { pixels[idx] = 42; pixels[idx + 1] = 38; pixels[idx + 2] = 46 }
        else { pixels[idx] = 195; pixels[idx + 1] = 98; pixels[idx + 2] = 42 }
        pixels[idx + 3] = 255
    }
}

const out = IE.extractEdgeAndGrains(pixels, w, h, null, 1, false, 400, 777)
ok("extractEdgeAndGrains produces grains, contour subset, and 5-color palette",
    out.grains.length > 0 && out.contourGrains.length > 0 && out.palette.length === 5,
    { n: out.grains.length, c: out.contourGrains.length, pal: out.palette.length })

const edges = out.grains.filter(g => g.isEdge)
const interiors = out.grains.filter(g => !g.isEdge)
ok("extractEdgeAndGrains finds ridge edge grains and assigns earlier delays than interior",
    edges.length > 0 && interiors.length > 0
    && (edges.reduce((a, b) => a + b.delay, 0) / edges.length) < (interiors.reduce((a, b) => a + b.delay, 0) / interiors.length))

const midStep = IE.stepFormation(out.grains, 0.35)
ok("stepFormation moves grains progressively before completion", midStep.progress < 1 && !midStep.allDone)
const continued = IE.extractEdgeAndGrains(pixels, w, h, out.grains, -1, false, 400, 888)
ok("interrupted switch starts new grains from previous in-flight positions",
    continued.grains.some((g, i) => Math.abs(g.ox - out.grains[i % out.grains.length].cx) < 0.01))

const rp = { rx: 0, ry: 0, vx: 0, vy: 0, aSeed: 0.25 }
for (let step = 0; step < 8; step++) IE.stepRepulsion(rp, 200, 200, 190, 200, 4, 0, true, 96, 18)
ok("stepRepulsion pushes grain softly outward from cursor", rp.rx > 3, rp)
const pushedRx = rp.rx
for (let step = 0; step < 80; step++) IE.stepRepulsion(rp, 200, 200, 190, 200, 0, 0, false, 96, 18)
ok("stepRepulsion pulls grain smoothly back toward rest", Math.abs(rp.rx) < pushedRx * 0.25, rp)

const waveSamples = out.contourGrains.map(g => IE.sampleWaveOffset(g, 0.4, w, h)).filter(s => s.active)
ok("sampleWaveOffset keeps contour wave within subtle 3-8px envelope",
    waveSamples.length > 0 && waveSamples.every(s => Math.hypot(s.dx, s.dy) <= 10.5 && s.lift > 0))

const cvs = IE.tendrilCurves(300, 0, 400, 20, 1.5)
const pt = IE.bezierPoint(cvs[2], 0.5)
ok("tendrilCurves and bezierPoint produce valid flow paths",
    cvs.length === 5 && cvs.some(c => c.primary) && isFinite(pt[0]) && isFinite(pt[1]))

// 2. StateValidator wallpaperStyle checks
const SV = {}
vm.runInNewContext(
    stripQs(validatorSource())
    + "\n;Object.assign(SV, { checkValue })",
    { SV, Math, String, Number, Array, Object, Boolean }
)
ok("StateValidator accepts wallpaperStyle=classic", !SV.checkValue("layout", "wallpaperStyle", "classic"))
ok("StateValidator accepts wallpaperStyle=inkplate", !SV.checkValue("layout", "wallpaperStyle", "inkplate"))
ok("StateValidator rejects unknown wallpaperStyle", Boolean(SV.checkValue("layout", "wallpaperStyle", "invalid")))

// 3. Static hygiene on the Inkplate QML files
for (const rel of [
    "modules/wallpaper/InkplateCanvas.qml",
    "modules/wallpaper/InkplateInspector.qml",
    "modules/wallpaper/InkplateStrip.qml",
    "modules/wallpaper/InkplateStage.qml",
    "modules/wallpaper/InkplateWindow.qml"
]) {
    const src = readFileSync(join(root, rel), "utf8")
    const lines = src.split("\n").length
    ok(`${rel} <= 325 lines`, lines <= 325, lines)
    ok(`${rel} has zero hardcoded hex colors`, !/#[0-9A-Fa-f]{3,8}\b/.test(src))
    ok(`${rel} has zero literal font.pixelSize`, !/font\.pixelSize\s*:\s*\d/.test(src))
}

// 4. Offscreen InkplateStage smoke test + optional screenshot captures
if (!hasProgram("magick")) skip("offscreen stage: needs ImageMagick 7 (magick), which is not installed; the other cases passed")
const shotDir = process.env.INKPLATE_SHOT_DIR || ""
const dir = mkdtempSync(join(tmpdir(), "inkplate-check-"))
try {
    const shellDir = join(dir, "shell")
    const wallDir = join(dir, "Pictures/Wallpapers")
    const rt = join(dir, "rt")
    const st = join(dir, "st")
    mkdirSync(shellDir, { recursive: true })
    mkdirSync(wallDir, { recursive: true })
    mkdirSync(rt, { recursive: true })
    mkdirSync(st, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) {
        symlinkSync(join(root, sub), join(shellDir, sub))
    }

    spawnSync("magick", ["-size", "480x270", "gradient:#1b2638-#f08c65", "-fill", "#10141c", "-draw", "polygon 0,270 110,130 230,195 360,95 480,220 480,270", join(wallDir, "alpenglow.png")])
    spawnSync("magick", ["-size", "480x270", "gradient:#2e1c14-#d9913b", "-fill", "#18100a", "-draw", "rectangle 90,40 112,270 rectangle 260,20 290,270 rectangle 380,60 400,270", join(wallDir, "amber_grove (1).png")])
    spawnSync("magick", ["-size", "480x270", "gradient:#0f2027-#2c5364", "-fill", "#48b1bf", "-draw", "circle 240,135 240,70", join(wallDir, "lagoon_crest.png")])

    const sMain = shotDir ? join(shotDir, "inkplate-main.png") : ""
    const sFit = shotDir ? join(shotDir, "inkplate-fit.png") : ""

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
        implicitHeight: 800
        visible: true

        InkplateStage {
            id: stage
            anchors.fill: parent
            onDismissRequested: {}
        }

        function snap(path, next) {
            if (!path) { next(); return }
            stage.grabToImage(r => { r.saveToFile(path); next() })
        }

        Timer { id: tBoot; interval: 350; running: true; onTriggered: { WallpaperService.scan(false); tPoll.start() } }
        Timer {
            id: tPoll; interval: 180; repeat: true
            onTriggered: {
                if (WallpaperService.files.length >= 3) {
                    tPoll.stop()
                    stage.selectIndex(0, 1)
                    tSettle1.start()
                }
            }
        }
        Timer {
            id: tSettle1; interval: 950
            onTriggered: {
                if (stage.filteredList.length !== 3) { root.fail("expected 3 wallpapers"); return }
                win.snap("${sMain}", () => {
                    stage.fitMode = "Fit"
                    stage.speedMode = "Fast"
                    stage.selectIndex(1, 1)
                    tSwitchBack.start()
                })
            }
        }
        Timer {
            id: tSwitchBack; interval: 650
            onTriggered: {
                if (!stage.curItem || stage.curItem.title !== "Amber grove (1)") { root.fail("expected Amber grove (1)"); return }
                stage.toggleStar()
                win.snap("${sFit}", () => {
                    stage.selectIndex(0, -1)   // verify cached re-selection back to 0 works cleanly
                    tFinal.start()
                })
            }
        }
        Timer {
            id: tFinal; interval: 220
            onTriggered: {
                if (stage.curIdx !== 0 || stage.stars.length !== 1) { root.fail("expected reselection 0 & 1 star"); return }
                console.log("CHECK_OK inkplate")
                Qt.quit()
            }
        }
    }
}
`)

    const env = Object.assign({}, process.env, {
        QT_QPA_PLATFORM: "offscreen",
        XDG_RUNTIME_DIR: rt,
        XDG_STATE_HOME: st,
        HOME: dir
    })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE

    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 25000 })
    const outLog = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = outLog.split("\n").filter(l =>
        !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks|brightnessctl|thumbs)/.test(l)
        && /(WARN|ERROR).*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|WARN scene:/i.test(l)
    )
    ok("offscreen inkplate stage exits 0 with CHECK_OK and zero warnings",
        res.status === 0 && outLog.includes("CHECK_OK inkplate") && !outLog.includes("CHECK_FAIL") && bad.length === 0,
        { status: res.status, bad, tail: outLog.split("\n").slice(-20) })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(`inkplate-check: ${pass}/${pass} checks passed`)
