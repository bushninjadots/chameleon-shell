#!/usr/bin/env node
// inkform-launcher-check — validates InkformEngine math, StateValidator launcherStyle, static QML hygiene,
// and offscreen InkformStage runtime (idle ring, letter formation/Firefox, dynamic morph/Firewall, clip mode).
import assert from "node:assert/strict"
import { mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { validatorSource } from "./validator-source.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let pass = 0
function ok(name, cond, detail) {
    assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
    pass++
}

const stripQs = s => s.replace(/^\.(pragma|import)\s+.*$/gm, "")

// 1. InkformEngine pure JS tests
const IE = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "modules/launcher/InkformEngine.js"), "utf8"))
    + "\n;Object.assign(IE, { LETTER_MS, GLYPH_MS, STROKE_TIME, contour, ringHome, createParticles, stepRepulsion, extractIconMask, diffEdit, orderStrokePixels, buildFormationDots, computeMorphTargets, streamCurves, symbolForItem, toFileUrl, pullFromBackground, sampleBgGridColor })",
    { IE, Math, String, Number, Array, Object, Boolean, Map, isFinite, isNaN }
)

ok("contour finite across ring", isFinite(IE.contour(1.2, 0.3, 4.5)))
const ptsPool = IE.createParticles(300, 123)
ok("createParticles creates pool with airborne subset", ptsPool.length === 300 && ptsPool.some(p => p.airborne) && ptsPool.some(p => !p.airborne))
const rh = IE.ringHome(ptsPool[0], 200, 200, 120, 0)
ok("ringHome finite coordinates", isFinite(rh[0]) && isFinite(rh[1]), rh)

const deIns = IE.diffEdit("fir", "fire", 3)
ok("diffEdit tracks insertion at end", deIns.insertedStart === 3 && deIns.insertedEnd === 4 && deIns.delta === 1, deIns)
const deMid = IE.diffEdit("fre", "fire", 1)
ok("diffEdit tracks insertion in middle", deMid.insertedStart === 1 && deMid.insertedEnd === 2 && deMid.delta === 1, deMid)
const deBs = IE.diffEdit("fire", "fir", 4)
ok("diffEdit tracks backspace", deBs.delta === -1 && deBs.insertedEnd === deBs.insertedStart, deBs)

const bfs = IE.orderStrokePixels([[10, 10], [50, 50], [11, 10], [12, 10], [10, 11]])
ok("orderStrokePixels visits connected neighbors before distant jump",
    bfs.length === 5 && bfs[bfs.length - 1][0] === 50, bfs)

const formDots = IE.buildFormationDots([[100, 100], [101, 100], [102, 100]], 1000, ptsPool.filter(p => p.airborne), 1200, 500, 220, 240, 130, 0, false, { i: 0 })
ok("buildFormationDots assigns stagger & curve bend", formDots.length === 3 && isFinite(formDots[0].bend), formDots[0])

const iconMask = [[0.2, 0.2, "rgb(255,120,40)"], [0.5, 0.5, "rgb(255,120,40)"], [0.8, 0.8, "rgb(255,120,40)"]]
const wordPts = [[120, 200], [124, 200], [128, 200]]
ok("computeMorphTargets assigns icon & word destinations", IE.computeMorphTargets(ptsPool, wordPts, iconMask, { x: 300, y: 200, size: 74 }, 220, 240, 150, 0) === true)
ok("computeMorphTargets routes particles to icon and word with color", ptsPool.some(p => !p.airborne && p.icon && p.color === "rgb(255,120,40)") && ptsPool.some(p => !p.airborne && !p.icon))
ok("computeMorphTargets still forms icon at idle (empty wordPoints)",
    IE.computeMorphTargets(ptsPool, [], iconMask, { x: 300, y: 200, size: 74 }, 220, 240, 150, 0) === false
    && ptsPool.some(p => !p.airborne && p.icon))

// 1b. InkformIcon.stripPlate: a plated icon keeps its glyph only, or its rim when it has none; a sparse letter is left whole
const II = {}
vm.runInNewContext(stripQs(readFileSync(join(root, "modules/launcher/InkformIcon.js"), "utf8")) + "\n;Object.assign(II, { stripPlate })",
    { II, Math, Map, Uint8ClampedArray })
const icon = (w, h, px) => { const b = new Uint8ClampedArray(w * h * 4); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const c = px(x, y); if (c) b.set([c[0], c[1], c[2], 255], (y * w + x) * 4) } return b }
const alphaAt = (b, w, x, y) => b[(y * w + x) * 4 + 3]
const plated = icon(20, 20, (x, y) => (x >= 2 && x < 18 && y >= 2 && y < 18) ? ((x >= 8 && x < 12 && y >= 6 && y < 14) ? [250, 250, 250] : [40, 90, 200]) : null)
const stripped = II.stripPlate(plated, 20, 20, 1)
ok("stripPlate drops a plate's interior", alphaAt(stripped, 20, 5, 10) === 0)
ok("stripPlate keeps the glyph and leaves no box around it", alphaAt(stripped, 20, 10, 10) === 255 && alphaAt(stripped, 20, 2, 10) === 0)
const blank = icon(20, 20, (x, y) => (x >= 2 && x < 18 && y >= 2 && y < 18) ? [40, 90, 200] : null)
ok("stripPlate keeps the rim of a plate with nothing on it", alphaAt(II.stripPlate(blank, 20, 20, 1), 20, 2, 10) === 255 && alphaAt(II.stripPlate(blank, 20, 20, 1), 20, 10, 10) === 0)
const shaded = icon(40, 40, (x, y) => (x >= 2 && x < 38 && y >= 2 && y < 38) ? ((x >= 14 && x < 26 && y >= 12 && y < 28) ? [250, 250, 250] : [20 + 4 * y, 60 + 3 * y, 200 - 3 * x]) : null)
const lit = II.stripPlate(shaded, 40, 40, 1)
ok("stripPlate drops a plate with a gradient too", alphaAt(lit, 40, 6, 30) === 0 && alphaAt(lit, 40, 32, 8) === 0 && alphaAt(lit, 40, 20, 20) === 255)
const letter = icon(20, 20, (x, y) => (Math.abs(x - y) <= 1 || Math.abs(19 - x - y) <= 1) ? [240, 240, 240] : null)
ok("stripPlate leaves a sparse glyph (a letter symbol) whole", II.stripPlate(letter, 20, 20, 1) === letter)
ok("extractIconMask still reads stripped bytes", IE.extractIconMask(stripped, 20, 20, 1, "rgb(1,2,3)").pts.length > 12)

const rp = { x: 200, y: 200, rx: 0, ry: 0, vx: 0, vy: 0, a: 0.25 }
for (let step = 0; step < 8; step++) IE.stepRepulsion(rp, 190, 200, 4, 0, true, 110, 18)
ok("stepRepulsion pushes particle softly outward from pointer", rp.rx > 4, { rx: rp.rx, ry: rp.ry })
const pushedRx = rp.rx
for (let step = 0; step < 80; step++) IE.stepRepulsion(rp, 190, 200, 0, 0, false, 110, 18)
ok("stepRepulsion pulls particle smoothly back toward rest", Math.abs(rp.rx) < pushedRx * 0.25, rp)

const rawImg = new Uint8Array(16 * 16 * 4)
for (let py = 4; py < 12; py++) for (let px = 4; px < 12; px++) {
    const idx = (py * 16 + px) * 4
    rawImg[idx] = 240; rawImg[idx + 1] = 100; rawImg[idx + 2] = 30; rawImg[idx + 3] = 255
}
const maskOut = IE.extractIconMask(rawImg, 16, 16, 1, "rgb(255,77,26)", [240, 240, 240])
ok("extractIconMask tight-normalizes pixels & extracts vivid RGB",
    maskOut.pts.length === 64 && maskOut.pts[0][0] <= 0.12 && maskOut.pts[63][0] >= 0.88 && maskOut.accent.indexOf("rgb(") === 0, maskOut.accent)

const curves = IE.streamCurves(320, 240, [100, 146, 192], 520, 1, 146, 130, 0)
ok("streamCurves generates 8+3+3=14 curves", curves.length === 14 && curves.filter(c => c.active).length === 8, curves.length)
ok("symbolForItem handles cmd, web, clip, app",
    IE.symbolForItem({ command: true, sub: "Arithmetic" }, false) === "="
    && IE.symbolForItem({ web: true, name: "Search Web" }, false) === "W"
    && IE.symbolForItem({ isImage: false, id: "7" }, true) === "#"
    && IE.symbolForItem({ name: "Firefox" }, false) === "F")

const pullPt = IE.pullFromBackground(ptsPool[0], 1160, 520, 320, 260, 150, 1.2)
ok("pullFromBackground computes streamline position, trail, and smooth fade",
    pullPt.length === 5 && pullPt.every(isFinite) && pullPt[4] >= 0 && pullPt[4] <= 1, pullPt)

const bgGrid = new Uint8Array(2 * 2 * 4)
bgGrid[0] = 220; bgGrid[1] = 90; bgGrid[2] = 40; bgGrid[3] = 255
const bgCol = IE.sampleBgGridColor(bgGrid, 2, 2, 10, 10, 200, 200, "rgb(1,2,3)", [240, 240, 240])
ok("sampleBgGridColor samples wallpaper pixel into lifted rgb()", bgCol.indexOf("rgb(") === 0 && bgCol !== "rgb(1,2,3)", bgCol)

// 2. StateValidator & static hygiene checks
const SV = {}
vm.runInNewContext(
    stripQs(validatorSource())
    + "\n;Object.assign(SV, { checkValue })",
    { SV, Math, String, Number, Array, Object, Boolean }
)
ok("StateValidator accepts launcherStyle=classic", !SV.checkValue("layout", "launcherStyle", "classic"))
ok("StateValidator accepts launcherStyle=inkform", !SV.checkValue("layout", "launcherStyle", "inkform"))
ok("StateValidator rejects unknown launcherStyle", Boolean(SV.checkValue("layout", "launcherStyle", "bogus")))
for (const v of ["off", "on", "music"]) ok("StateValidator accepts launcherSilk=" + v, !SV.checkValue("layout", "launcherSilk", v))
ok("StateValidator rejects unknown launcherSilk", Boolean(SV.checkValue("layout", "launcherSilk", "loud")))

for (const rel of ["modules/launcher/InkformCanvas.qml", "modules/launcher/InkformStage.qml", "modules/launcher/InkformResultsFx.qml", "modules/launcher/InkformLauncherWindow.qml"]) {
    const src = readFileSync(join(root, rel), "utf8")
    const lines = src.split("\n").length
    ok(`${rel} <= 325 lines`, lines <= 325, lines)
    ok(`${rel} has zero hardcoded hex colors`, !/#[0-9A-Fa-f]{3,8}\b/.test(src))
    ok(`${rel} has zero literal font.pixelSize`, !/font\.pixelSize\s*:\s*\d/.test(src))
    if (rel === "modules/launcher/InkformStage.qml") ok("InkformStage.qml has zero Theme.hudMuted", !/\bTheme\.hudMuted\b/.test(src))
}

const canvas = readFileSync(join(root, "modules/launcher/InkformCanvas.qml"), "utf8")
ok("Arrival wheel previews wake the ink field", /wheelPreview: true\s+onPreviewChanged: root.motionRequested\(\)/.test(canvas))
ok("Search has an Arrival fallback for software and shader errors", canvas.includes("GraphicsInfo.Software || ringShader.status === ShaderEffect.Error") && canvas.includes("fallbackOnly: true"))

// 2b. The clear launcher (layout.launcherBackdrop "transparent") lays nothing behind itself: no blur or glass rule may match its
// layer, and the ring draws no haze (it was cut off as a grey box on the wallpaper)
const HG = {}
vm.runInNewContext(readFileSync(join(root, "services/hypr/HyprGlassConfig.js"), "utf8").replace(/^\.pragma library/m, "") + "\n;Object.assign(HG, { BLUR_NAMESPACE_REGEX, LAYER_NAMESPACES })", { HG })
ok("no blur or glass on the clear launcher", !new RegExp(HG.BLUR_NAMESPACE_REGEX).test("chameleon-launcher-clear") && new RegExp(HG.BLUR_NAMESPACE_REGEX).test("chameleon-launcher")
    && !HG.LAYER_NAMESPACES.some(n => n[0] === "chameleon-launcher-clear") && readFileSync(join(root, "modules/launcher/InkformLauncherWindow.qml"), "utf8").includes('"chameleon-launcher-clear"'))
const canvasSrc = readFileSync(join(root, "modules/launcher/InkformCanvas.qml"), "utf8")
ok("no haze behind the clear launcher's ring", /haloFloor: root\.clear \? 0/.test(canvasSrc) && /root\.clear \? 0 : Math\.max/.test(canvasSrc))
// 2c. the ink is drawn from a picture of the screen: taken before the launcher shows, never written to disk, never waited for long
const groundSrc = readFileSync(join(root, "modules/launcher/InkformGround.qml"), "utf8")
const groundSh = readFileSync(join(root, "tools/ink-ground.sh"), "utf8").replace(/^#.*$/gm, "")
ok("the picture of the screen stays in memory", /dir="\$\{XDG_RUNTIME_DIR:\?/.test(groundSh) && /mktemp "\$dir\//.test(groundSh) && !/\/tmp|TMPDIR|tee/.test(groundSh))
ok("and is removed once it is read, or not wanted", /unloadImage\(shot\.source\)\s+root\.drop\(\)/.test(groundSrc) && /else root\.drop\(\)/.test(groundSrc) && /onDestruction: remove\(\)/.test(groundSrc)
    && /find\.running = false; remove\(\)/.test(groundSrc) && /onExited: if \(root\.px\) root\.remove\(\)/.test(groundSrc))
{
    const run = mkdtempSync(join(tmpdir(), "ink-ground-")), bin = mkdtempSync(join(tmpdir(), "ink-grim-"))
    writeFileSync(join(bin, "grim"), "#!/bin/bash\n[[ -z \"$SLOW\" ]] || sleep 1\n[[ -z \"$FAIL\" ]] || exit 1\nto=\"${@: -1}\"\nif [[ \"$to\" == - ]]; then echo P6; else echo P6 > \"$to\"; fi\n", { mode: 0o700 })
    const sh = (args, more = {}, timeout = 0) => spawnSync("bash", [join(root, "tools/ink-ground.sh"), ...args], { encoding: "utf8", timeout, env: { PATH: bin + ":" + process.env.PATH, XDG_RUNTIME_DIR: run, ...more } })
    writeFileSync(join(run, "other.ppm"), "")
    const one = sh(["DP-1"]).stdout.trim(), mode = statSync(one).mode & 0o777, two = sh(["DP-1"]).stdout.trim(), left = readdirSync(run).length
    sh(["--remove", join(run, "other.ppm")]); sh(["--remove", two])
    ok("one private picture at a time, and it removes only its own", mode === 0o600 && left === 2 && readdirSync(run).join() === "other.ppm")
    ok("a failed picture leaves nothing", sh(["DP-1"], { FAIL: "1" }).status !== 0 && readdirSync(run).length === 1)
    const cut = sh(["DP-1"], { SLOW: "1" }, 400)     // closed while the picture is being taken; grim goes on for a moment
    spawnSync("sleep", ["1.2"])
    ok("nor does one that is stopped halfway", cut.signal === "SIGTERM" && readdirSync(run).join() === "other.ppm")
    rmSync(run, { recursive: true }); rmSync(bin, { recursive: true })
}
const pullSrc = readFileSync(join(root, "modules/launcher/InkformPull.qml"), "utf8")
ok("the pull rests once the last piece has landed", /running: root\.flying/.test(pullSrc) && /flying: root\.allowed && \(root\.leaving \? root\.circling : root\.time < root\.landed\)/.test(pullSrc) && /!InkLevel\.plain && !InkLevel\.light/.test(pullSrc))
const leaveSrc = readFileSync(join(root, "modules/launcher/InkformLeave.qml"), "utf8"), winSrc = readFileSync(join(root, "modules/launcher/InkformLauncherWindow.qml"), "utf8")
ok("giving the words back takes no input and holds nothing up", /mask: Ui\.launcherOpen \? null : passThrough/.test(winSrc) && /keyboardFocus: Ui\.launcherOpen \? /.test(winSrc) && /able: stage\.pulling/.test(winSrc) && /if \(open\) \{ reset\(\)/.test(leaveSrc))
ok("every way out ends, also when no window comes", ["home", "flow", "fade"].every(id => new RegExp(`id: ${id};.*onFinished: root\\.reset\\(\\)`).test(leaveSrc)) && /id: patience; interval: \d{4}; onTriggered: fade\.restart/.test(leaveSrc) && /onDestruction: watch\(false\)/.test(leaveSrc))
const letterSrc = readFileSync(join(root, "modules/launcher/InkformLetters.qml"), "utf8"), pullText = readFileSync(join(root, "modules/launcher/InkformPull.qml"), "utf8")
ok("letters are only looked for around the ring, when the pull may move at all", /value: root\.lively \? Qt\.rect\(/.test(pullText) && /lively: !InkLevel\.plain && !InkLevel\.light/.test(pullText) && /r\.width <= 0 \|\|.*Theme\.motionSpeed <= 0\) return/.test(groundSrc))
ok("three at most fly to a typed letter, and take no input", /from\.length < (?:3|Math\.min\(3, room\))/.test(letterSrc) && !/MouseArea|TapHandler|HoverHandler|\bfocus\b|Keys\./.test(letterSrc))
{
    // a page written with the known shapes: a word on light paper, one on dark paper, one outside the part looked in
    const known = JSON.parse(readFileSync(join(root, "tools/ink-letters.json"), "utf8")), W = 768, H = 192, px = Buffer.alloc(W * H * 3, 240)
    for (let y = 96; y < H; y++) px.fill(30, y * W * 3, (y + 1) * W * 3)
    const word = (text, y0, ink) => [...text].forEach((c, i) => {
        const [a, hex] = known[c].split(" ")[0].split(":"), bits = BigInt("0x" + hex), h = 24, w = Math.max(3, Math.round(h * a / 1000)), x0 = 20 + i * 60
        for (let y = 0; y < h; y++) for (let x = 0; x < w; x++)
            if (bits >> BigInt(Math.floor(y / h * 12) * 9 + Math.floor(x / w * 9)) & 1n) px.fill(ink, ((y0 + y) * W + x0 + x) * 3, ((y0 + y) * W + x0 + x) * 3 + 3)
    })
    word("want", 12, 20); word("fox", 110, 230); word("q", 160, 230)
    const folder = mkdtempSync(join(tmpdir(), "ink-letters-")), file = join(folder, "page.ppm")
    const read = (data, w, h, args) => { writeFileSync(file, Buffer.concat([Buffer.from(`P6\n${w} ${h}\n255\n`), data])); return spawnSync("python3", ["-I", "-S", join(root, "tools/ink-letters.py"), file, ...args], { encoding: "utf8" }) }
    const part = ["0", "0", "1", "0.8"], res = read(px, W, H, part), got = JSON.parse(res.stdout || "{}")
    ok("the letters on a picture are found, with their place and paper, and nothing outside the part", Object.keys(got).sort().join("") === "afnotwx" && Math.abs(got.w[0][0] - 20) < 3 && Math.abs(got.w[0][1] - 12) < 3
        && got.w[0][4] === 0xf0f0f0 && got.f[0][4] === 0x1e1e1e, { got, err: res.stderr })
    const twice = Buffer.alloc(W * H * 12)
    for (let y = 0; y < H * 2; y++) for (let x = 0; x < W * 2; x++) px.copy(twice, (y * W * 2 + x) * 3, ((y >> 1) * W + (x >> 1)) * 3, ((y >> 1) * W + (x >> 1)) * 3 + 3)
    const big = JSON.parse(read(twice, W * 2, H * 2, [...part, String(W)]).stdout || "{}")
    ok("on a scaled screen the same, in pixels of the picture", Object.keys(big).sort().join("") === "afnotwx" && big.w[0].slice(0, 4).every((v, i) => v === 2 * got.w[0][i]), big)
    const noise = Buffer.alloc(W * H * 3); for (let i = 0; i < noise.length; i++) noise[i] = (i * 7919 ^ i >> 5) & 255
    ok("a picture without writing gives none", read(noise, W, H, part).stdout.trim() === "{}")
    ok("a broken picture stops nothing", read(Buffer.alloc(0), 0, 0, []).stdout.trim() === "{}" && /catch \(e\)/.test(groundSrc))
    rmSync(folder, { recursive: true, force: true })
}
ok("the launcher waits at most 300 ms for it", /interval: 300; running: root\.wanted && !root\.real/.test(groundSrc) && /settled: !wanted \|\| real \|\| late/.test(groundSrc))
{
    const m = { exports: {} }
    new Function("module", readFileSync(join(root, "modules/launcher/InkformScreen.js"), "utf8").replace(".pragma library", "") + "\nmodule.exports = { brightness, colours }")(m)
    const pic = (left, right) => Array.from({ length: 32 * 18 }, (_, i) => [...(i % 32 < 16 ? left : right), 255]).flat()
    const two = pic([20, 60, 200], [10, 10, 10])
    ok("it knows the bright and the dark side", m.exports.brightness(pic([255, 255, 255], [0, 0, 0]), 32, 18, 0, 0, 0.5, 1) > 0.99 && m.exports.brightness(two, 32, 18, 0.5, 0, 0.5, 1) < 0.01 && m.exports.brightness(null, 32, 18, 0, 0, 1, 1) === -1)
    ok("it finds the screen's own colours, and none on a grey one", m.exports.colours(two, 32, 18).length === 1 && m.exports.colours(two, 32, 18)[0].b > 0.7
        && m.exports.colours(pic([200, 30, 30], [30, 60, 200]), 32, 18).length === 2 && m.exports.colours(pic([90, 90, 90], [20, 20, 20]), 32, 18).length === 0)
}

// 3. Offscreen InkformStage smoke + optional PNG renders
const shotDir = process.env.INKFORM_SHOT_DIR || ""
const dir = mkdtempSync(join(tmpdir(), "inkform-check-"))
try {
    const shellDir = join(dir, "shell")
    const rt = join(dir, "rt")
    const st = join(dir, "st")
    mkdirSync(shellDir, { recursive: true })
    mkdirSync(rt, { recursive: true })
    mkdirSync(st, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) {
        symlinkSync(join(root, sub), join(shellDir, sub))
    }

    // a real image file, so the row icon loads on a machine without Firefox
    const appIcon = join(dir, "firefox.svg")
    writeFileSync(appIcon, '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48"><circle cx="24" cy="24" r="20"/></svg>')

    const sIdle = shotDir ? join(shotDir, "inkform-idle.png") : ""
    const sFiles = shotDir ? join(shotDir, "inkform-files.png") : ""
    const sTrans = shotDir ? join(shotDir, "inkform-trans.png") : ""
    const sCalc = shotDir ? join(shotDir, "inkform-calc.png") : ""
    const sEmpty = shotDir ? join(shotDir, "inkform-empty.png") : ""

    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.launcher
import "./modules/launcher/LauncherCommands.js" as Cmd

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }

    FloatingWindow {
        id: stageWin
        implicitWidth: 1280
        implicitHeight: 720
        visible: true

        QtObject {
            id: mockLauncher
            property string query: ""
            property int currentIndex: 0
            property bool clipMode: false
            readonly property string activeMode: Cmd.activeMode(query, clipMode)
            readonly property var apps: [
                { id: "firefox", name: "Firefox", sub: "Web Browser", icon: "${appIcon}", entry: {} },
                { id: "firefox-nightly", name: "Firefox Nightly", sub: "Beta Browser", icon: "", entry: {} },
                { id: "firewall", name: "Firewall Settings", sub: "Network Security", icon: "", entry: {} },
                { id: "terminal", name: "Terminal", sub: "Shell Console", icon: "utilities-terminal", entry: {} },
                { id: "spotify", name: "Spotify", sub: "Music Player", icon: "", entry: {} },
                { id: "code", name: "Code", sub: "Editor", icon: "", entry: {} }
            ]
            readonly property var clips: [
                { id: "41", text: "systemctl --user restart chameleon.service", isImage: false },
                { id: "40", text: "IMAGE · 1920x1080 png", isImage: true },
                { id: "39", text: "https://github.com/bushninjadots/chameleon-shell", isImage: false }
            ]
            readonly property var results: {
                if (clipMode) {
                    const q = query.trim().toLowerCase()
                    return q ? clips.filter(c => c.text.toLowerCase().indexOf(q) >= 0) : clips
                }
                if (activeMode === "files") return [
                    { smart: true, command: true, file: true, fileKind: "open", kind: "OPEN", name: "Open ~/Documents", sub: "File manager", path: "/home/bender/Documents" },
                    { smart: true, command: true, file: true, fileKind: "dir", kind: "DIR", name: "inkform/", sub: "Folder", path: "/home/bender/Documents/inkform" },
                    { smart: true, command: true, file: true, fileKind: "file", kind: "FILE", name: "notes.md", sub: "4.2 KB", path: "/home/bender/Documents/notes.md" }
                ]
                if (activeMode === "trans") return [
                    { smart: true, command: true, kind: "TRANS", name: "Hola mundo", sub: "EN → ES · Enter copy", value: "Hola mundo" }
                ]
                const cr = Cmd.rows(query, [])
                if (cr.length && !cr[0].autoCalc) return cr
                const q = query.trim().toLowerCase()
                if (!q) return apps.slice(0, 5)
                const base = apps.filter(a => a.name.toLowerCase().indexOf(q) >= 0).slice(0, 5)
                return cr.concat(base).concat([{ smart: true, web: true, kind: "[W]", url: "https://example.com", name: "Search \\"" + query + "\\" → Little Zen", sub: "", icon: "" }])
            }
            onQueryChanged: currentIndex = 0
            function switchMode(m) { clipMode = (m === "clip"); query = ""; currentIndex = 0 }
            function setToolMode(m) {
                if (m === "clip") { switchMode("clip"); return }
                if (m === "apps") { switchMode("apps"); return }
                clipMode = false
                query = ({ files: "~/", calc: "= ", units: "# ", trans: "tr es ", emoji: ": " })[m] || ""
                currentIndex = 0
            }
            function openActiveFolder() { return false }
            function moveSelection(d) { if (results.length > 0) currentIndex = (currentIndex + d + results.length) % results.length }
            function launchIndex(i) {}
            function openWebQuery() {}
            function smart(n) {}
            function deleteClipAt(i) {}
        }

        InkformStage {
            id: view
            anchors.fill: parent
            launcher: mockLauncher
            onDismissRequested: {}
        }

        function snap(path, next) {
            if (!path) { next(); return }
            view.grabToImage(r => { r.saveToFile(path); next() })
        }

        Timer {
            id: tIdle; interval: 420; running: true
            onTriggered: {
                if (view.res.length !== 5) { root.fail("expected 5 initial apps"); return }
                stageWin.snap("${sIdle}", () => {
                    mockLauncher.query = "~/Documents/"
                    tFiles.start()
                })
            }
        }
        Timer {
            id: tFiles; interval: 360
            onTriggered: {
                if (view.res[0].kind !== "OPEN" || view.res[1].kind !== "DIR") { root.fail("expected file browser rows"); return }
                stageWin.snap("${sFiles}", () => {
                    mockLauncher.query = "tr es hello world"
                    tTrans.start()
                })
            }
        }
        Timer {
            id: tTrans; interval: 360
            onTriggered: {
                if (view.res[0].kind !== "TRANS" || view.res[0].name !== "Hola mundo") { root.fail("expected live translation row"); return }
                stageWin.snap("${sTrans}", () => {
                    mockLauncher.query = "= sqrt(144)+2^3"
                    tCalc.start()
                })
            }
        }
        Timer {
            id: tCalc; interval: 360
            onTriggered: {
                if (view.res[0].kind !== "CALC" || view.res[0].name !== "20") { root.fail("expected CALC 20"); return }
                stageWin.snap("${sCalc}", () => {
                    mockLauncher.query = "zzqxnomatches"
                    tEmpty.start()
                })
            }
        }
        function relLum(c) {
            const lin = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
            return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
        }
        function contrastOverBase(fg, bg) {
            const a = fg.a
            const comp = Qt.rgba(fg.r * a + bg.r * (1 - a), fg.g * a + bg.g * (1 - a), fg.b * a + bg.b * (1 - a), 1)
            const l1 = relLum(comp), l2 = relLum(bg)
            return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05)
        }

        Timer {
            id: tEmpty; interval: 300
            onTriggered: {
                if (!view.emptyMatches || view.res.length !== 1 || !view.res[0].web) { root.fail("no-match state must keep the web fallback"); return }
                stageWin.snap("${sEmpty}", () => {
                    ShellState.set("theme", "hudContrast", "dark")
                    tDarkHud.start()
                })
            }
        }
        Timer {
            id: tDarkHud; interval: 160
            onTriggered: {
                if (!Theme.darkInk || Theme.hudScrimAlpha !== 0) { root.fail("expected hudContrast=dark active"); return }
                if (view.backdropAlpha < 0.54) { root.fail("backdropAlpha fell below 0.54: " + view.backdropAlpha); return }
                if (Qt.colorEqual(view.fgSub, Theme.base) || Qt.colorEqual(view.fgDim, Theme.base)) { root.fail("foreground resolved to Theme.base"); return }
                const cSub = stageWin.contrastOverBase(view.fgSub, Theme.base)
                const cDim = stageWin.contrastOverBase(view.fgDim, Theme.base)
                if (cSub < 4.5 || cDim < 4.5) { root.fail("low contrast under dark HUD sub=" + cSub.toFixed(2) + " dim=" + cDim.toFixed(2)); return }
                console.log("CHECK_OK inkform-launcher")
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
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l =>
        !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks|brightnessctl)/.test(l)
        && /(WARN|ERROR).*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|WARN scene:/i.test(l)
    )
    ok("offscreen inkform stage exits 0 with CHECK_OK and zero warnings",
        res.status === 0 && out.includes("CHECK_OK inkform-launcher") && !out.includes("CHECK_FAIL") && bad.length === 0,
        { status: res.status, bad, tail: out.split("\n").slice(-20) })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(`inkform-launcher-check: ${pass}/${pass} checks passed`)
