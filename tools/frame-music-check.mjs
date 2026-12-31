#!/usr/bin/env node
// frame-music-check — the frame swell's pure parts: input curve, envelopes, the frame bays handed to the shader, the
// saved-value limits, and that the compiled shader's uniforms are the ones the QML sets.
import { readFileSync } from "node:fs"
import vm from "node:vm"
import { fileURLToPath } from "node:url"
import { validatorSource } from "./validator-source.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
const src = p => readFileSync(root + p, "utf8")
function lib(path, names) {
    const box = { console }
    vm.runInNewContext((/StateValidator/.test(path) ? validatorSource() : src(path)).replace(/^\.pragma library/m, "").replace(/^\.import .*$/gm, "") + "\n;__out = { " + names.join(", ") + " }", box)
    return box.__out
}
let failed = 0, n = 0
const ok = (name, cond, got) => { n++; if (!cond) { failed++; console.log("FAIL " + name + (got === undefined ? "" : " " + JSON.stringify(got))) } }

const FM = lib("components/FrameMusicMath.js", ["drive", "bayUniforms", "filletOf", "bands", "relief", "loudness", "ease", "demoLevels", "smoothLevels", "applyProfile", "PROFILES", "BANDS", "hear", "follow"])
const G = lib("components/Geometry.js", ["cutoutBays", "cutoutPath"])
const V = lib("services/state/StateValidator.js", ["checkValue"])

ok("silence stays silent", FM.drive(0, 2, 1) === 0)
ok("compression lifts quiet bins", FM.drive(0.1, 1, 1) > FM.drive(0.1, 1, 0) + 0.1)
ok("compression keeps loud and quiet in order", FM.drive(0.9, 1, 1) > FM.drive(0.1, 1, 1))
ok("drive never passes 1", FM.drive(5, 2.5, 0) === 1)
const inRange = list => list.every(v => v >= 0 && v <= 1)
ok("twelve bands in 0..1", (b => b.length === FM.BANDS && inRange(b))(FM.bands(FM.demoLevels(0.4))))
ok("no spectrum: flat bands", FM.bands([]).every(v => v === 0))
ok("fewer bins than bands still fills every band", FM.bands([1, 1, 1]).every(v => Math.abs(v - 1) < 1e-9))
ok("louder in, higher out", FM.bands([0.8, 0.2].flatMap(v => Array(6).fill(v))).every((v, i) => i < 6 ? v > 0.7 : v < 0.6))
ok("relief spreads bands and keeps their average place", (b => b[0] < 0.4 && b[1] > 0.6 && inRange(b))(FM.relief([0.4, 0.6], 0.6)))
ok("easing is frame-rate independent", Math.abs(FM.ease(FM.ease(0, 1, 0.01, 0.1, 0.5), 1, 0.01, 0.1, 0.5) - FM.ease(0, 1, 0.02, 0.1, 0.5)) < 1e-9)
ok("smoothing keeps a flat spectrum flat and softens a spike", FM.smoothLevels([0.5, 0.5, 0.5], 3).every(v => Math.abs(v - 0.5) < 1e-9) && FM.smoothLevels([0, 1, 0], 1)[1] === 0.5)
// what the swell works out once for each spectrum is what the single steps give, and a list eases like its numbers
const song = FM.demoLevels(0.3), byHand = FM.bands(FM.smoothLevels(FM.applyProfile(song.map(v => FM.drive(v, 1.2, 0.3)), "bass", 0.7), 3)), same = (a, b) => a.length === b.length && a.every((v, i) => Math.abs(v - b[i]) < 1e-12)
ok("hearing a spectrum in one go changes nothing", (h => same(h.bands, byHand) && h.loud === FM.loudness(byHand))(FM.hear(song, 1.2, 0.3, "bass", 0.7, 3)))
ok("no sound: twelve zeros", (h => h.bands.length === 12 && h.bands.every(v => v === 0) && h.loud === 0)(FM.hear([], 1, 0.1, "flat", 0.7, 2)))
ok("the spectrum itself is left alone", (from => (FM.smoothLevels(from, 2), same(from, [0, 1, 0])))([0, 1, 0]))
ok("a list eases like its numbers", same(FM.follow([0, 1], [1, 0], 0.016, 0.04, 0.3, 0), [FM.ease(0, 1, 0.016, 0.04, 0.3), FM.ease(1, 0, 0.016, 0.04, 0.3)]))
ok("peaks go up at once and end on their target", same(FM.follow([0.2, 0.501], [0.9, 0.5], 0.001, 0, 0.5, 0.002), [0.9, 0.5]))
const flat = Array(9).fill(0.5)
ok("flat profile and zero strength change nothing", FM.applyProfile(flat, "flat", 1) === flat && FM.applyProfile(flat, "bass", 0) === flat)
ok("bass lifts the low end, treble the high end", (b => b[0] > b[8])(FM.applyProfile(flat, "bass", 1)) && (b => b[0] < b[8])(FM.applyProfile(flat, "treble", 1)))
ok("every profile the settings offer exists", Object.keys(FM.PROFILES).every(p => !V.checkValue("geometry", "frameMusic.profile", p)))
ok("the preview beat stays in range", [0, 0.1, 0.25, 0.5, 3.7].every(t => inRange(FM.demoLevels(t))))

const opts = { chamfer: 20, radius: 0, barX: 0, barW: 0, topTabs: [{ x0: 40, x1: 240, depth: 30, slope: 8, radius: 0 }] }
const bays = G.cutoutBays(10, 10, 1910, 1070, opts)
ok("the swell gets the plate's cut corner", bays.corner.chamfer === 20 && bays.corner.radius === 0, bays.corner)
const u = FM.bayUniforms(bays.top.map(b => Object.assign({}, b, { x0: b.x0 - 10, x1: b.x1 - 10 })), 6)
ok("a tab becomes one bay, relative to the opening", u.length === 6 && u[0][0] === 130 && u[0][1] === 92 && u[0][2] === 30 && u[1][2] === 0, u)
const wing = FM.bayUniforms([{ x0: 13, x1: 360, depth: 36, slope: 31, wall: "left" }, { x0: 1550, x1: 1889, depth: 36, slope: 31, wall: "right" }], 6)
ok("a wing at the side of the screen runs on into it: no shoulder of its own there", wing[0][0] - wing[0][1] < -300 && wing[0][0] + wing[0][1] === 329
    && wing[1][0] + wing[1][1] > 2200 && wing[1][0] - wing[1][1] === 1581, wing)
ok("a plain frame has no bays", FM.bayUniforms(G.cutoutBays(10, 10, 1910, 1070, {}).top, 6).every(b => b[2] === 0))
const many = FM.bayUniforms([0, 1, 2, 3].map(i => ({ x0: i * 100, x1: i * 100 + 60, depth: 20 + i, slope: 4 })), 2)
ok("more tabs than slots: the last ones merge, none is lost", many.length === 2 && many[1][0] === 230 && many[1][2] === 23, many)
ok("an opening too small has none", G.cutoutBays(0, 0, 10, 10, {}) === null && G.cutoutPath(0, 0, 10, 10, {}) === "")

const set = (k, v) => V.checkValue("geometry", "frameMusic." + k, v)
ok("saved settings in range pass", !set("depth", 40) && !set("crestStrength", 1.26) && !set("sensitivity", 1.35) && !set("edges", ["top"]))
ok("absurd values are refused", [["depth", 1e9], ["opacity", -5], ["smoothing", 1e9], ["taper", 0.9], ["glow", "x"]].every(([k, v]) => set(k, v) !== ""))
ok("early builds' leftover keys still load", !V.checkValue("geometry", "frameMusic", { demo: false, cornerRadius: 24 }))

// every uniform in the shader source is in the compiled shader and set by the QML
for (const [shader, user, least] of [["frame-music-swell", "FrameSwellField", 20], ["panel-swell", "PanelSwell", 10]]) {
    const frag = src("components/shaders/" + shader + ".frag").replace(/#include "([\w-]+\.glsl)"/g, (_, f) => src("components/shaders/" + f)), qml = src("components/" + user + ".qml")
    const uniforms = [...frag.slice(frag.indexOf("uniform buf"), frag.indexOf("} u;")).matchAll(/^\s+(?:vec[24]|float|mat4) (\w+);/gm)].map(m => m[1]).filter(k => !k.startsWith("qt_"))
    ok(shader + ": uniforms found", uniforms.length > least, uniforms.length)
    for (const k of uniforms) ok(user + " sets " + k, new RegExp("property (vector[24]d|matrix4x4) " + k + ":").test(qml))
    ok(shader + ": a compiled shader is there", readFileSync(root + "components/shaders/" + shader + ".frag.qsb").length > 1000)
}

// open panels swell with the frame
const curved = FM.bayUniforms([{ x0: 0, x1: 100, depth: 20, slope: 10, curve: "concave" }], 1)[0]
ok("S-curved shoulders are marked for the shader", curved[3] === -0.5 && curved[1] === 40, curved)
ok("a shoulder rounds at most half its slope", FM.filletOf([{ depth: 30, slope: 40, radius: 99 }]) === 25 && FM.filletOf([]) === 0)
for (const f of ["modules/island/BarPopoutStage.qml", "modules/BentoControlCenter.qml", "modules/HerdrDrawer.qml", "modules/island/IslandPopup.qml"])
    ok(f + " swells with the frame", /Ui\.panelSwell\(/.test(src(f)) && /PopoutOutline \{[\s\S]{0,400}swell: /.test(f.endsWith("BarPopoutStage.qml") ? src("modules/island/BarPopoutOutline.qml") : src(f)))
ok("a panel at rest is drawn without the extra layer", /layer\.enabled: swelling/.test(src("components/PopoutOutline.qml")) && /presence > 0\.002/.test(src("components/PopoutOutline.qml")))


// audit of 2026-12-26
const field = src("components/shaders/frame-music-swell.frag"), panel = src("components/shaders/panel-swell.frag"), card = src("modules/customizer/FrameMusicSection.qml")
ok("static colours close the loop without a seam, on the frame and on panels", /still = 0\.08 - 0\.08 \* cos\(theta\)/.test(field) && /hue = 0\.08 - 0\.08 \* cos\(theta\)/.test(panel) && !/hue = local \* 0\.16/.test(field + panel))
ok("no crack between two cells", !/sqrt\(abs\(sin/.test(field + panel))
ok("ribbon has its own waves, on panels too", /u\.effects\.w < 1\.5\) wave = 1\.1 \* sin/.test(field) && /u\.wave\.y < 1\.5\) ripple = 1\.1 \* sin/.test(panel))
ok("a panel's corner light follows the corner it draws", /pow\(r - side, 2\.5\)/.test(panel))
ok("the light reaches up to a floating bar beside its notch", /-10\.0 - u\.cover\.z/.test(field) && /barBeside/.test(src("components/FrameSwellField.qml")))
ok("a ready style is one change, and none silences the effects", /set\("geometry", "frameMusic", Object\.assign/.test(card) && !/effectStrength: 0\.0,/.test(card))
ok("a slowed-down swell tries full speed again with the next song", /if \(running\) root\._half = false/.test(src("components/FrameMusicSwell.qml")))

// the empty middle is left out of the mesh by the same sums the pixels use, and closed when something crosses it
const ring = src("components/shaders/frame-music-swell.vert"), shared = src("components/shaders/frame-music-swell.glsl")
ok("mesh and pixels agree where the empty middle begins", /float emptyFrom\(/.test(shared) && /emptyFrom\(reach, deepestOf\(\)\)/.test(ring) && /> emptyFrom\(reachMax, deepest\)/.test(field))
ok("drops, lightning and every widget count for the middle", [0, 1, 2, 3, 4, 5].every(i => ring.includes("u.drop" + i)) && [0, 1, 2, 3, 4, 5, 6, 7].every(i => ring.includes("hung(u.panel" + i + ")")) && /u\.boltGlow/.test(ring) && /u\.pull0\.w, u\.pull1\.w\) \+ u\.crest\.z/.test(ring))
const mover = src("components/FrameMusicSwell.qml")
ok("a spectrum is worked out once, again with every setting it depends on", /if \(!root\._heard\) root\._heard = FM\.hear/.test(mover) && /onLevelsChanged: root\._heard = null/.test(mover) && ["sensitivity", "compression", "profile", "accentStrength", "smoothing", "_playing", "demo"].every(k => new RegExp("_hearing: \\[.*root\\." + k + "\\b").test(mover)))
ok("the moving numbers go to the shader in one go", /field\.take\(bands, peaks\)/.test(mover) && !/swell\.(bands|peaks)/.test(src("components/FrameSwellField.qml")))

const layer = src("modules/FrameMusicLayer.qml")
ok("it listens only while something plays", /listening: wantAudio && \(AudioService\.playbackStreamRunning \|\| MprisService\.playing\)/.test(layer))
ok("the preview beat is never saved", !/frameMusic\.demo|cfg\.demo/.test(layer + card))

// one frame (Bryce, 2026-12-26: "the swell is the frame")
ok("no frame, no swell", /frameMoves: ShellState\.bezelWidth > 0 && /.test(src("services/Ui.qml")) && /active: \(Ui\.frameLives \|\| Ui\.framePointed\) &&/.test(src("shell.qml")) && /framePointed: ShellState\.bezelWidth > 0 && /.test(src("services/Ui.qml")) && /on: \(Ui\.frameLives \|\| points !== null\) &&/.test(layer) && /points: ShellState\.bezelWidth > 0 && /.test(layer) && /swells: Ui\.frameMoves/.test(layer))
ok("no setting makes a second frame", !/respectBars|audioReactive/.test(layer + card + src("services/state/GeometryState.qml")))
ok("one card holds the frame and its movement", /FrameMusicSection \{/.test(src("modules/customizer/ScreenFrameCard.qml")) && !/FrameMusic/.test(src("modules/customizer/BarDecalsTab.qml")))
ok("switching it on by shortcut brings the frame", /if \(on && !\(ShellState\.bezelWidth > 0\)\) customizer\.setScreenFrame\(true\)/.test(src("shell.qml")))

const bezel = src("modules/ScreenBezelLayer.qml"), swell = src("components/FrameMusicSwell.qml")
ok("one line: the resting frame drops its rim while the swell draws it", /!swelling && !paint\.joined && finish\.border/.test(bezel) && /Ui\.setFrameSwell\(outputName, drawsFrame\)/.test(layer))
ok("both frames take their paint from one place", /BezelPaint \{/.test(bezel) && /BezelPaint \{/.test(layer))
ok("the line goes back when the layer goes away", /Component\.onDestruction: \{\s*Ui\.setFrameSwell\(win\.outputName, false\)/.test(layer))
ok("nothing is drawn at rest", /presence > 0\.002/.test(swell))

console.log(failed ? "frame-music-check: " + failed + " of " + n + " failed" : "PASS frame-music-check: " + n + " cases")
process.exit(failed ? 1 : 0)
