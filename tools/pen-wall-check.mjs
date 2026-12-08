#!/usr/bin/env node
// pen-wall-check — the procedural wallpapers: Faultline (kept from the pen.dev sandbox) and the live Silk ribbons
// (modules/wallpaper/Procedural*.qml, components/shaders/wall-faultline.frag). 1) ProceduralCatalog.js resolves it and its
// overrides, and the six removed styles resolve to null; 2) wall-faultline.frag.qsb is fresh and the removed shaders are
// gone; 3) offscreen it is STATIC: a mounted item draws, its time never moves and its frame timer is off at rest;
// 4) the pointer lens and an event ripple wake the timer, ease, and let it stop again once settled.
//   PEN_WALL_SHOTS=/some/dir  also saves one PNG per style there (visual review).
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync, existsSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (name, cond, info) => { if (cond) console.log("PASS " + name); else { failed++; console.log("FAIL " + name, info === undefined ? "" : JSON.stringify(info, null, 1)) } }

// 1. catalog
const src = readFileSync(join(root, "modules/wallpaper/ProceduralCatalog.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
const C = vm.createContext({}); vm.runInContext(src, C)
const want = ["Faultline", "Silk"]
ok("catalog lists Faultline and Silk", JSON.stringify(C.names()) === JSON.stringify(want) && JSON.stringify(Array.from(C.STYLES)) === '["faultline","silk"]', C.names())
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
    ok("silk look defaults to sea and validates", t.look === "sea" && C.resolve("silk", { look: "threads" }).silk.look === "threads" && C.resolve("silk", { look: "x" }).silk.look === "sea")
}
for (const s of ["contours", "planes", "field", "grid", "terrain", "daybreak"]) ok("wall-" + s + ".frag removed", !existsSync(join(root, "components/shaders/wall-" + s + ".frag")) && !existsSync(join(root, "components/shaders/wall-" + s + ".frag.qsb")))

// 2. qsb freshness (only this port's shaders; tools/build-shaders.sh --check covers all of them)
const qsb = "/usr/lib/qt6/bin/qsb"
if (existsSync(qsb)) {
    const tmp = mkdtempSync(join(tmpdir(), "pen-wall-qsb-"))
    try {
        for (const s of C.STYLES.concat(["silk-sea", "silk-threads"])) {
            const name = s === "silk" ? "particle-wave" : s.startsWith("silk-") ? s : "wall-" + s      // Silk draws with SilkField's shaders
            const f = join(root, "components/shaders/" + name + ".frag"), out = join(tmp, s + ".qsb")
            const r = spawnSync(qsb, ["--glsl", "100 es,120,150", "--hlsl", "50", "--msl", "12", "-o", out, f], { encoding: "utf8" })
            ok(name + ".frag compiles and its .qsb is fresh", r.status === 0 && existsSync(f + ".qsb") && Buffer.compare(readFileSync(out), readFileSync(f + ".qsb")) === 0, r.stdout + r.stderr)
        }
    } finally { rmSync(tmp, { recursive: true, force: true }) }
} else console.log("SKIP qsb freshness (qt6-shadertools missing)")

// 2b. every wall-*.frag shares one uniform block (lens / pulse included)
{
    const block = s => (readFileSync(join(root, "components/shaders/wall-" + s + ".frag"), "utf8").match(/uniform buf \{[\s\S]*?\};/) || [""])[0]
    const ref = block("faultline")
    ok("faultline declares the lens and pulse uniforms", /vec4 lens;/.test(ref) && /vec4 pulse;/.test(ref))
    const fsrc = readFileSync(join(root, "components/shaders/wall-faultline.frag"), "utf8")
    ok("wall-faultline.frag uses lens and pulse", /lens\.z/.test(fsrc) && /pulse\.y/.test(fsrc))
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
    function flowOf(w) { for (const c of w.children) if (c.item && c.item.flow !== undefined) return c.item.flow; return NaN }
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
                    silkA.glide(1)
                    if (silkA.silkBusy !== true) { root.fail("glide did not raise the silk frame rate"); return }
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
                if (AudioService.spectrumUsers !== 0) { root.fail("cava held with no player: " + AudioService.spectrumUsers); return }
                if (imp.lensStrength !== 0 || imp.pulseStrength !== 0) { root.fail("lens without a pointer"); return }
                if (root.shots) { still.grabToImage(r => { r.saveToFile(root.shots + "/wall-faultline.png"); lensed.grabToImage(r2 => { r2.saveToFile(root.shots + "/wall-faultline-lens.png"); silkA.grabToImage(r3 => { r3.saveToFile(root.shots + "/wall-silk-lagoon.png"); silkB.grabToImage(r4 => { r4.saveToFile(root.shots + "/wall-silk-custom.png"); console.log("CHECK_OK pen-wall"); Qt.quit() }) }) }) }); return }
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
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !/(hyprland socket|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|shader|ShaderEffect)|ERROR|WARN scene:|WARN qml:/i.test(l))
    ok("offscreen: Faultline mounts, compiles, stays static at rest, wakes for lens + ripple and settles; Silk drifts in its colours; zero warnings", out.includes("CHECK_OK pen-wall") && !out.includes("CHECK_FAIL") && bad.length === 0,
       { status: res.status, bad, tail: out.split("\n").slice(-20) })
    if (process.env.PEN_WALL_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
