#!/usr/bin/env node
// pen-wall-check — the procedural wallpapers: Faultline (kept from the pen.dev sandbox), the live Silk ribbons and the
// Koi pond (modules/wallpaper/Procedural*.qml, modules/wallpaper/koi/, components/shaders/wall-faultline.frag). 1) ProceduralCatalog.js resolves it and its
// overrides, and the six removed styles resolve to null; 2) wall-faultline.frag.qsb is fresh and the removed shaders are
// gone; 3) offscreen it is STATIC: a mounted item draws, its time never moves and its frame timer is off at rest;
// 4) the pointer lens and an event ripple wake the timer, ease, and let it stop again once settled; 5) the Koi engine
// (imported in node) steps deterministically and rasterises glyphs, and offscreen a koi pond draws, takes a paw and food,
// and a pond that is not live draws one still frame and stops; 6) ASCII (modules/wallpaper/ascii): every look resolves,
// both passes compile fresh, a live field advances and takes a ripple, a still one holds t = 40, software shows Theme.base.
//   PEN_WALL_SHOTS=/some/dir  also saves one PNG per style there (visual review).
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync, existsSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { isNoDesktopWarning, SKIPPED } from "./check-env.mjs"
import { sameShader } from "./qsb-same.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0, skipped = 0
const skipPart = reason => { skipped++; console.log("SKIP " + reason) }
const ok = (name, cond, info) => { if (cond) console.log("PASS " + name); else { failed++; console.log("FAIL " + name, info === undefined ? "" : JSON.stringify(info, null, 1)) } }

// 1. catalog
const src = readFileSync(join(root, "modules/wallpaper/ProceduralCatalog.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
const C = vm.createContext({}); vm.runInContext(src, C)
const want = ["Faultline", "Silk", "Koi", "ASCII"]
ok("catalog lists Faultline, Silk, Koi and ASCII", JSON.stringify(C.names()) === JSON.stringify(want) && JSON.stringify(Array.from(C.STYLES)) === '["faultline","silk","koi","ascii"]', C.names())
for (const gone of ["contours", "planes", "field", "grid", "terrain", "daybreak", "Synth Horizon", "Overcast Route"]) ok("removed " + gone + " resolves to null", C.resolve(gone, {}) === null)
for (const n of want) { const r = C.resolve(n, null); ok("entry " + n + " resolves", r && C.isStyle(r.style) && r.name === n && r.fps > 0 && r.renderScale > 0, r) }
for (const s of C.STYLES) { const r = C.resolve(s, {}); ok("style " + s + " resolves", r && r.style === s, r) }
ok("off: empty choice", C.resolve("", {}) === null)
ok("unknown choice is null", C.resolve("lava", {}) === null)
const o = C.resolve("faultline", { hue: "signal", seed: 99, fps: 500, renderScale: 0.1, bands: "x" })
ok("overrides clamp and hue follows a token", o.hueFrom === "signal" && o.seed === 99 && o.fps === 60 && o.renderScale === 0.25 && o.bands === 9, o)
ok("entry name resolves like the style", C.resolve("Faultline", null).seed === 39 && C.resolve("faultline", null).seed === 39)
{
    const t = C.resolve("silk", null).silk, l = C.resolve("Silk", { palette: "lagoon", crestHue: 1 }).silk
    const c = C.resolve("silk", { palette: "custom", crestHue: 400, bodyHue: -30, glowHue: "x", vivid: 2, speed: 9 }).silk
    ok("silk follows the theme by default", t && t.theme === true && t.palette === "theme" && t.speed === 1, t)
    ok("silk palette fixes its hues", l.theme === false && l.crest === C.PALETTES.lagoon.crest && l.body === C.PALETTES.lagoon.body, l)
    ok("silk custom hues wrap and clamp", c.crest === 40 && c.body === 330 && c.glow === C.SILK.glowHue && c.vivid === 1 && c.speed === 3, c)
    ok("silk unknown palette falls back to theme", C.resolve("silk", { palette: "lava" }).silk.theme === true)
    ok("faultline carries no silk block", C.resolve("faultline", null).silk === null)
    const k = C.resolve("koi", null).koi, kc = C.resolve("Koi", { count: 99, speed: 0.01, palette: "lava", cell: 5, idleFps: 0 }).koi
    ok("koi defaults", k && k.count === 9 && k.palette === "classic" && k.theme === false && k.speed === 1 && k.idleFps === 10 && k.schemes.length > 0, k)
    ok("koi overrides clamp and unknown palette falls back", kc.count === 24 && kc.speed === 0.25 && kc.palette === "classic" && kc.cell === 1.6 && kc.idleFps === 2, kc)
    ok("koi theme palette", C.resolve("koi", { palette: "theme" }).koi.theme === true && C.themeSchemes([{ h: -1, s: 0, l: 0.1 }])[0].red[1] === 0)
    ok("non-koi styles carry no koi block", C.resolve("silk", null).koi === null && C.resolve("faultline", null).koi === null)
    // ASCII: every look resolves with its own id, ramp and palette; overrides clamp; unknown keys fall back
    const ids = new Set()
    for (const l of C.ASCII_LOOKS) {
        const a = C.resolve("ascii", { look: l.key }).ascii
        ids.add(a.id)
        ok("ascii look " + l.key + " resolves", a.look === l.key && a.id === l.id && a.ramp === l.ramp && a.ramp.length >= 2 && Array.from(a.ramp).length <= 16
           && a.ramp[0] === " " && (a.theme || (a.stops && a.stops.length === 3)) && /^(ascii\.rest|asciiground|original)$/.test(l.src), a)
    }
    ok("ascii looks have distinct shader ids 0..n-1 and 10+ looks", ids.size === C.ASCII_LOOKS.length && C.ASCII_LOOKS.length >= 10 && Math.max(...ids) === C.ASCII_LOOKS.length - 1)
    const ad = C.resolve("ascii", null).ascii, ax = C.resolve("ASCII", { look: "lava!", palette: "x", charset: "x", speed: 9, cellSize: "huge", density: 0, scale: 9 }).ascii
    ok("ascii defaults", ad.look === C.ASCII.look && ad.palette === "look" && ad.charset === "look" && ad.speed === 1 && ad.cellSize === "md" && ad.idleFps === 15, ad)
    ok("ascii overrides clamp and unknown keys fall back", ax.look === C.ASCII.look && ax.palette === "look" && ax.charset === "look" && ax.speed === 3 && ax.cellSize === "md" && ax.density === 0.25 && ax.scale === 2, ax)
    ok("ascii palettes and charsets", C.resolve("ascii", { palette: "theme" }).ascii.theme === true && C.resolve("ascii", { palette: "ember" }).ascii.stops === C.ASCII_PALETTES.ember.stops
       && C.resolve("ascii", { charset: "blocks" }).ascii.ramp === C.ASCII_CHARSETS.blocks.ramp && Object.values(C.ASCII_CHARSETS).every(c => Array.from(c.ramp).length <= 16 && c.ramp[0] === " ")
       && C.ASCII_PALETTE_KEYS.every(k => k === "look" || k === "theme" || C.ASCII_PALETTES[k]))
    ok("non-ascii styles carry no ascii block", C.resolve("silk", null).ascii === null && C.resolve("koi", null).ascii === null)
    ok("silk look defaults to sea and validates", t.look === "sea" && C.resolve("silk", { look: "threads" }).silk.look === "threads" && C.resolve("silk", { look: "x" }).silk.look === "sea")
}
for (const s of ["contours", "planes", "field", "grid", "terrain", "daybreak"]) ok("wall-" + s + ".frag removed", !existsSync(join(root, "components/shaders/wall-" + s + ".frag")) && !existsSync(join(root, "components/shaders/wall-" + s + ".frag.qsb")))

// 2. qsb freshness (only this port's shaders; tools/build-shaders.sh --check covers all of them)
const qsb = "/usr/lib/qt6/bin/qsb"
if (existsSync(qsb)) {
    const tmp = mkdtempSync(join(tmpdir(), "pen-wall-qsb-"))
    try {
        for (const s of ["faultline", "silk", "koi", "silk-sea", "silk-threads"]) {
            const name = s === "silk" ? "particle-wave" : s.startsWith("silk-") ? s : s === "koi" ? "koi-pond" : "wall-" + s      // Silk draws with SilkField's shaders
            // koi-pond.frag lives beside the pond and needs GLSL 150+ (unsigned integers in its hash)
            const f = join(root, s === "koi" ? "modules/wallpaper/koi/koi-pond.frag" : "components/shaders/" + name + ".frag"), out = join(tmp, s + ".qsb")
            const r = spawnSync(qsb, ["--glsl", s === "koi" ? "300 es,150,330" : "100 es,120,150", "--hlsl", "50", "--msl", "12", "-o", out, f], { encoding: "utf8" })
            ok(name + ".frag compiles and its .qsb is fresh", r.status === 0 && existsSync(f + ".qsb") && sameShader(out, f + ".qsb"), r.stdout + r.stderr)
        }
        // the ASCII wallpaper's two passes (GLSL 150+ like koi: an unsigned-integer hash)
        for (const name of ["ascii-field", "ascii-glyph"]) {
            const f = join(root, "modules/wallpaper/ascii/" + name + ".frag"), out = join(tmp, name + ".qsb")
            const r = spawnSync(qsb, ["--glsl", "300 es,150,330", "--hlsl", "50", "--msl", "12", "-o", out, f], { encoding: "utf8" })
            ok(name + ".frag compiles and its .qsb is fresh", r.status === 0 && existsSync(f + ".qsb") && sameShader(out, f + ".qsb"), r.stdout + r.stderr)
        }
    } finally { rmSync(tmp, { recursive: true, force: true }) }
} else skipPart("shader freshness: needs qsb (qt6-shadertools), not found at " + qsb)
{
    const fs = readFileSync(join(root, "modules/wallpaper/ascii/ascii-field.frag"), "utf8")
    const cases = [...fs.matchAll(/case (\d+): o = look/g)].map(m => Number(m[1]))
    ok("ascii-field.frag has a case for every look id (the last as default)", C.ASCII_LOOKS.every(l => l.id === C.ASCII_LOOKS.length - 1 || cases.includes(l.id)) && /default: o = look/.test(fs), cases)
    ok("ascii licences and attribution", existsSync(join(root, "modules/wallpaper/ascii/LICENSE-ascii-rest")) && existsSync(join(root, "modules/wallpaper/ascii/LICENSE-asciiground"))
       && /bas3line\/ascii/.test(fs) && /Eoic\/ASCIIGround/.test(fs))
    // light themes: the glyph pass takes a tone (ink floor, mask gamma, glow) and the field pass writes its glow in alpha
    const gs = readFileSync(join(root, "modules/wallpaper/ascii/ascii-glyph.frag"), "utf8"), af = readFileSync(join(root, "modules/wallpaper/ascii/AsciiField.qml"), "utf8")
    ok("ascii tone: the glyph pass reads tone + the field's glow, AsciiField sets a lighter-floor tone on light bases", /vec4 tone;/.test(gs) && /tone\.y\)/.test(gs) && /property vector4d tone: view\.tone/.test(af)
       && /view\.dark \? Qt\.vector4d\([^)]*\) : Qt\.vector4d\(0\.6/.test(af) && /clamp\(o\.w, 0\.0, 1\.0\)\)/.test(fs))
}

// 2b. every wall-*.frag shares one uniform block (lens / pulse included)
{
    const block = s => (readFileSync(join(root, "components/shaders/wall-" + s + ".frag"), "utf8").match(/uniform buf \{[\s\S]*?\};/) || [""])[0]
    const ref = block("faultline")
    ok("faultline declares the lens and pulse uniforms", /vec4 lens;/.test(ref) && /vec4 pulse;/.test(ref))
    const fsrc = readFileSync(join(root, "components/shaders/wall-faultline.frag"), "utf8")
    ok("wall-faultline.frag uses lens and pulse", /lens\.z/.test(fsrc) && /pulse\.y/.test(fsrc))
}

// 2c. the Koi engine in node: two ponds given the same events give the same frames, and a koi rasterises to glyphs
{
    const kd = join(root, "modules/wallpaper/koi/")
    const KE = await import(kd + "KoiEngine.mjs"), KR = await import(kd + "KoiRaster.mjs"), KS = await import(kd + "KoiScene.mjs"), KP = await import(kd + "KoiPaint.mjs")
    const cfg = C.resolve("koi", { count: 4 }).koi
    const run = () => {
        const p = KE.create({ most: cfg.count })
        KE.resize(p, 480, 300, 10, 13)
        p.P = KP.palette([18, 20, 24], [230, 230, 228], true, cfg)
        KE.reset(p)
        const frames = []
        for (let i = 0; i < 60; i++) {
            if (i === 10) KE.poke(p, 240, 150)
            if (i === 20) KE.feed(p, 120, 100, 6)
            if (i === 30) KE.startle(p, 300, 150, 0.8)
            KE.advance(p, 1 / 24)
            KR.frame(p, 1)
            KS.waterStep(p, 0)
            frames.push(JSON.stringify(KS.encode(p)))
        }
        return { p, frames }
    }
    const a = run(), b = run()
    ok("koi: same events give the same frames", a.frames.length === 60 && a.frames.every((f, i) => f === b.frames[i]))
    const last = JSON.parse(a.frames[a.frames.length - 1])
    let glyphs = 0
    for (let i = 0; i < a.p.glyphA.length; i++) if (a.p.glyphA[i] > 0 && a.p.glyphCode[i] !== 32) glyphs++
    ok("koi: the koi rasterise to tiles and glyphs on a 48x24 grid", a.p.cols === 48 && a.p.rows === 24 && glyphs > 20 && last.tiles.length > 0 && last.glyphs.length > 0 && last.shade.length > 0,
       { cols: a.p.cols, rows: a.p.rows, glyphs, tiles: last.tiles.length })
    ok("koi: the paw and the food ran", a.p.fish.length === 4 && JSON.parse(a.frames[25]).food.length > 0 && JSON.parse(a.frames[15]).paws.length > 0)
    // the GPU path's worker side: 32 numbers per koi (spine inside its box), the markings table, ring echoes, the overlay
    const KG = await import(kd + "KoiGpu.mjs"), g = a.p
    const k = KG.koi(g), runs = KG.lut(g)
    let inBox = k.length === g.fish.filter(f => f.seen > 0).length * KG.PER
    for (let j = 0; inBox && j < k.length; j += KG.PER) for (let n = 0; n < 10; n++) inBox = inBox && k[j + n * 2] >= k[j + 24] && k[j + n * 2] <= k[j + 26] && k[j + n * 2 + 1] >= k[j + 25] && k[j + n * 2 + 1] <= k[j + 27]
    let depthOrder = true
    for (let j = KG.PER; j < k.length; j += KG.PER) depthOrder = depthOrder && k[j + 28] >= k[j - KG.PER + 28] - 0.9
    ok("koi gpu: every shown koi sends its spine inside its box, deepest first", inBox && k.length > 0 && depthOrder, { n: k.length / KG.PER })
    ok("koi gpu: the markings table has red and black runs", runs.length > 0 && runs.length % 5 === 0 && runs.some((v, i) => i % 5 === 4 && v === 1) && runs.some((v, i) => i % 5 === 4 && v === 2))
    KE.startle(g, 240, 150, 1); KE.advance(g, 0.3)
    const rr = KG.rings(g)
    KR.frame(g, 1, true)
    const ov = KS.encode(g, true)
    ok("koi gpu: a startle gives ring echoes (strongest first) and the overlay lists wake cells", rr.length === KG.RINGS * 4 && rr[3] > 0 && Math.abs(rr[3]) >= Math.abs(rr[7]) && ov.glyphs.length > 0 && ov.tiles.length === 0, { rings: rr.slice(0, 8), glyphs: ov.glyphs.length })
}

// 3. offscreen runtime
const shots = process.env.PEN_WALL_SHOTS || ""
const dir = mkdtempSync(join(tmpdir(), "pen-wall-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.wallpaper

ShellRoot {
    id: root
    settings.watchFiles: false
    property int waited: 0
    property real silkAt: 0
    property real asciiAt: 0
    function flowOf(w) { for (const c of w.children) if (c.item && c.item.flow !== undefined) return c.item.flow; return NaN }
    function pondOf(w) { for (const c of w.children) if (c.item && c.item.workerMs !== undefined) return c.item; return null }
    property real stillT: -1
    readonly property string shots: ${JSON.stringify(shots)}
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    FloatingWindow {
        implicitWidth: 780; implicitHeight: 580; visible: true      // the offscreen screen is 800x600: keep every item on it
        ProceduralWallpaperContent { id: still; width: 384; height: 216; choice: "faultline" }
        ProceduralWallpaperContent { id: tinted; x: 392; width: 384; height: 216; choice: "Faultline"; params: ({ hue: "signal" }) }
        ProceduralWallpaperContent { id: off; x: 0; y: 440; width: 100; height: 60; choice: "" }
        ProceduralWallpaperContent { id: removed; x: 110; y: 440; width: 100; height: 60; choice: "grid" }
        // Faultline skin imprint: a fake window block pressed into the dot field
        Item { id: fakeWins; width: 256; height: 120; visible: false
               Rectangle { x: 120; y: 10; width: 110; height: 90; radius: 8; color: "white" } }
        ProceduralWallpaperContent { id: imp; x: 220; y: 440; width: 256; height: 120; choice: "faultline"; imprintItem: fakeWins }
        // Silk: live drift in a palette, and a custom set with the pointer on it
        ProceduralWallpaperContent { id: silkA; x: 392; y: 230; width: 384; height: 216; choice: "silk"; params: ({ palette: "lagoon" }) }
        ProceduralWallpaperContent { id: silkB; x: 486; y: 452; width: 288; height: 120; choice: "Silk"; params: ({ palette: "custom", crestHue: 40, bodyHue: 330, glowHue: 200 })
                                     pointer: Qt.point(0.5, 0.5); pointerInside: true }
        // Koi: a live pond that gets a paw and food, and one that is not live (inactive) and so draws one still frame
        ProceduralWallpaperContent { id: koiA; x: 600; y: 300; width: 180; height: 140; choice: "koi"; tag: "check-a"; params: ({ count: 3 }) }
        ProceduralWallpaperContent { id: koiB; x: 600; y: 440; width: 180; height: 140; choice: "Koi"; tag: "check-b"; active: false; params: ({ palette: "theme" }) }
        Timer { interval: 900; running: true; onTriggered: { koiA.paw(90, 70); koiA.feed(40, 40) } }
        // ASCII: a live field with the pointer on it, and one that is not live (one still frame at t = 40)
        ProceduralWallpaperContent { id: asciiA; x: 0; y: 500; width: 200; height: 80; choice: "ascii"; params: ({ look: "rain" })
                                     pointer: Qt.point(0.5, 0.5); pointerInside: true }
        ProceduralWallpaperContent { id: asciiB; x: 210; y: 500; width: 200; height: 80; choice: "ASCII"; active: false; params: ({ look: "sea", palette: "theme" }) }
        // pointer lens (pointer inside, right of centre) + a ripple fired 1 s in
        ProceduralWallpaperContent { id: lensed; x: 0; y: 230; width: 384; height: 200; choice: "faultline" }
        Timer { interval: 300; running: true; onTriggered: { lensed.pointer = Qt.point(0.7, 0.45); lensed.pointerInside = true } }
        Timer { interval: 1000; running: true; onTriggered: lensed.pulse(-1) }
        Timer {
            interval: 250; running: true; repeat: true
            onTriggered: {
                root.waited += 250
                if (root.waited === 500) {
                    // at rest: drawing, but no frames and no drift
                    for (const it of [still, tinted, imp]) {
                        if (!it.config || it.config.style !== "faultline") { root.fail("config"); return }
                        if (it.failed || it.shaderLog.toLowerCase().indexOf("error") >= 0) { root.fail("shader failed: " + it.shaderLog + " api=" + GraphicsInfo.api); return }
                        if (it.animating || it.easing || it.time !== 0) { root.fail("not static at rest: animating " + it.animating + " time " + it.time); return }
                    }
                    if (off.config !== null || removed.config !== null || removed.animating) { root.fail("off / removed style still drawing"); return }
                    if (!lensed.animating) { root.fail("pointer did not wake the frame timer"); return }
                    for (const it of [silkA, silkB]) {
                        if (!it.silk || it.failed || it.shaderLog.toLowerCase().indexOf("error") >= 0) { root.fail("silk shader: " + it.shaderLog); return }
                        if (!(it.drift > 0)) { root.fail("silk is not drifting: " + it.drift); return }
                    }
                    if (!silkA.silkColors || silkB.silkColors.crest.hslHue < 0.09 || silkB.silkColors.crest.hslHue > 0.13) { root.fail("silk colours not applied"); return }
                    root.silkAt = silkA.drift
                    for (const it of [asciiA, asciiB]) {
                        if (!it.ascii || it.failed || it.shaderLog.toLowerCase().indexOf("error") >= 0) { root.fail("ascii shader: " + it.failed + " " + it.shaderLog); return }
                    }
                    root.asciiAt = asciiA.asciiTime
                    asciiA.pulse(-1)
                    if (!(asciiA.pulsePhase < 1) || asciiA.pulseDir !== -1) { root.fail("ascii pulse did not start"); return }
                    silkA.glide(1)
                    if (silkA.silkBusy !== true) { root.fail("glide did not raise the silk frame rate"); return }
                }
                if (root.waited === 1500) {
                    const a = root.pondOf(koiA), b = root.pondOf(koiB)
                    if (!a || !b || !koiA.koi) { root.fail("koi pond not loaded"); return }
                    if (!a.ready || !a.frame || !a.gpu || !(a.shown > 0)) { root.fail("koi pond not drawing on the GPU: ready " + a.ready + " gpu " + a.gpu + " koi " + a.shown); return }
                    if (!a.busy || !(a.frame.food.length > 0) || !(a.frame.paws.length > 0)) { root.fail("koi paw / food not running"); return }
                    if (!b.ready || !b.frame || b.live) { root.fail("still koi pond did not draw its frame"); return }
                    root.stillT = b.frame.t
                }
                if (root.waited === 1250) {
                    if (!(lensed.lensStrength > 0.9) || Math.abs(lensed.lensX - 0.7) > 0.05) { root.fail("lens did not ease in: " + lensed.lensStrength + " " + lensed.lensX); return }
                    if (!(lensed.pulsePhase > 0.1 && lensed.pulsePhase < 1) || lensed.pulseDir !== -1 || !lensed.animating) { root.fail("ripple not running: " + lensed.pulsePhase); return }
                }
                if (root.waited < 3000) return
                stop()
                if (lensed.animating || lensed.easing || lensed.pulsePhase !== 1) { root.fail("timer did not stop once settled: easing " + lensed.easing + " pulse " + lensed.pulsePhase); return }
                if (lensed.time !== 0 || still.time !== 0) { root.fail("time moved"); return }
                if (!(silkA.drift > root.silkAt + 1.5)) { root.fail("silk drift stalled: " + silkA.drift + " vs " + root.silkAt); return }
                if (!(silkB.lensStrength > 0.9)) { root.fail("silk pointer lens did not ease in: " + silkB.lensStrength); return }
                // the glide is a slow critically damped spring toward +0.22: well under way after 2.5 s, never past it
                if (!(root.flowOf(silkA) > 0.15 && root.flowOf(silkA) <= 0.2201)) { root.fail("glide not easing toward +0.22: " + root.flowOf(silkA)); return }
                if (!(asciiA.asciiTime > root.asciiAt + 1.5) || asciiA.pulsePhase !== 1 || !(asciiA.lensStrength > 0.9)) { root.fail("ascii: time " + asciiA.asciiTime + " vs " + root.asciiAt + ", pulse " + asciiA.pulsePhase + ", lens " + asciiA.lensStrength); return }
                if (asciiB.asciiTime !== 40 || asciiB.live) { root.fail("ascii: still field moved: " + asciiB.asciiTime); return }
                if (AudioService.spectrumUsers !== 0) { root.fail("cava held with no player: " + AudioService.spectrumUsers); return }
                if (imp.lensStrength !== 0 || imp.pulseStrength !== 0) { root.fail("lens without a pointer"); return }
                if (root.pondOf(koiB).frame.t !== root.stillT || !(root.pondOf(koiA).frame.t > 1.5)) { root.fail("koi: still pond moved or live pond stalled"); return }
                if (root.shots) { koiA.grabToImage(rk => rk.saveToFile(root.shots + "/wall-koi.png")); still.grabToImage(r => { r.saveToFile(root.shots + "/wall-faultline.png"); lensed.grabToImage(r2 => { r2.saveToFile(root.shots + "/wall-faultline-lens.png"); silkA.grabToImage(r3 => { r3.saveToFile(root.shots + "/wall-silk-lagoon.png"); silkB.grabToImage(r4 => { r4.saveToFile(root.shots + "/wall-silk-custom.png"); asciiA.grabToImage(r5 => { r5.saveToFile(root.shots + "/wall-ascii.png"); console.log("CHECK_OK pen-wall"); Qt.quit() }) }) }) }) }); return }
                console.log("CHECK_OK pen-wall"); Qt.quit()
            }
        }
    }
}
`)
    // QT_QUICK_BACKEND=rhi: the offscreen platform otherwise picks the software scene graph, which has no ShaderEffect
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", QT_QUICK_BACKEND: "rhi", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 30000 })
    // the software scene graph has no ShaderEffect: the koi pond falls back to the Canvas replay
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.modules.wallpaper

ShellRoot {
    settings.watchFiles: false
    FloatingWindow {
        implicitWidth: 400; implicitHeight: 300; visible: true
        ProceduralWallpaperContent { id: koi; width: 400; height: 300; choice: "koi"; tag: "check-soft"; params: ({ count: 3 }) }
        ProceduralWallpaperContent { id: asc; width: 100; height: 60; choice: "ascii" }
        Timer { interval: 400; running: true; onTriggered: koi.paw(200, 150) }
        Timer { interval: 2500; running: true; onTriggered: {
            let p = null
            for (const c of koi.children) if (c.item && c.item.workerMs !== undefined) p = c.item
            if (!asc.failed || !asc.ascii) console.log("CHECK_FAIL software ascii: not falling back to Theme.base")
            else if (!p || p.gpu || !p.ready || !p.frame || !(p.frame.tiles.length > 0) || !(p.frame.glyphs.length > 0) || !(p.frame.t > 1)) console.log("CHECK_FAIL software koi " + (p ? p.gpu + " " + p.ready : "none"))
            else console.log("CHECK_OK koi-soft")
            Qt.quit() } }
    }
}
`)
    const soft = spawnSync("quickshell", ["-p", shellDir], { env: Object.assign({}, env, { QT_QUICK_BACKEND: "software" }), encoding: "utf8", timeout: 30000 })
    const softOut = (soft.stdout || "") + "\n" + (soft.stderr || "")
    const softBad = softOut.split("\n").filter(l => /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type)|ERROR|WARN qml:/i.test(l))
    ok("offscreen, software scene graph: the koi pond falls back to the Canvas replay, draws and takes a paw; ASCII shows Theme.base; zero warnings", softOut.includes("CHECK_OK koi-soft") && softBad.length === 0,
       { status: soft.status, bad: softBad, tail: softOut.split("\n").slice(-12) })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !/(hyprland socket|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|shader|ShaderEffect)|ERROR|WARN scene:|WARN qml:/i.test(l))
    // Without a GPU driver Qt cannot create the renderer these shaders need, so nothing below would be a finding about them.
    // Any other warning (a TypeError, a missing property) is still a failure.
    const noGpuLine = /QRhiGles2: Failed to create|Failed to create RHI \(backend|Failed to create QRhi on the render thread|Failed to create graphics context for/
    if (/Failed to create RHI \(backend/.test(out) && !out.includes("CHECK_OK pen-wall") && bad.every(l => noGpuLine.test(l) || isNoDesktopWarning(l))) skipPart("live shaders (Faultline, Silk, Koi, ASCII): needs a GPU, Qt could not create an OpenGL context")
    else ok("offscreen: Faultline mounts, compiles, stays static at rest, wakes for lens + ripple and settles; Silk drifts in its colours; Koi swims, takes a paw and food, draws one still frame when not live; ASCII compiles, runs, takes a ripple and holds a still frame; zero warnings", out.includes("CHECK_OK pen-wall") && !out.includes("CHECK_FAIL") && bad.length === 0,
       { status: res.status, bad, tail: out.split("\n").slice(-20) })
    if (process.env.PEN_WALL_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : skipped ? SKIPPED : 0)
