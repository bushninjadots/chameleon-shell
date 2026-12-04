#!/usr/bin/env node
// pen-wall-check — procedural wallpapers ported from the pen.dev sandbox (modules/wallpaper/Procedural*.qml,
// components/shaders/wall-*.frag). 1) ProceduralCatalog.js resolves every sandbox entry, style name and override;
// 2) every wall-*.frag.qsb is fresh (same qsb flags as tools/build-shaders.sh); 3) offscreen quickshell mounts
// ProceduralWallpaperContent for all five styles, the shaders compile and time advances, with zero QML warnings;
// 4) the Faultline pointer lens + event ripple: every wall-*.frag declares the same lens / pulse uniforms, and offscreen a
// faultline item with a pointer inside eases its lens in and runs a pulse() ripple, while other styles ignore pulse().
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
const want = ["Overcast Route", "Synth Horizon", "Contour Indigo", "Shard Field", "Flow Rose", "Contour Ember", "Signal Planes", "Ultraviolet Grid", "Flow Moss", "Faultline", "Daybreak"]
ok("catalog lists the 11 sandbox procedural entries", JSON.stringify(C.names()) === JSON.stringify(want), C.names())
for (const n of want) { const r = C.resolve(n, null); ok("entry " + n + " resolves", r && C.isStyle(r.style) && r.name === n && r.fps > 0 && r.renderScale > 0, r) }
for (const s of C.STYLES) { const r = C.resolve(s, {}); ok("style " + s + " resolves", r && r.style === s, r) }
ok("off: empty choice", C.resolve("", {}) === null)
ok("unknown choice is null", C.resolve("lava", {}) === null)
const o = C.resolve("grid", { hue: "signal", seed: 99, fps: 500, renderScale: 0.1, bands: "x" })
ok("overrides clamp and hue follows a token", o.hueFrom === "signal" && o.seed === 99 && o.fps === 60 && o.renderScale === 0.25 && o.bands === 9, o)
ok("params.entry picks an entry", C.resolve("contours", { entry: "Contour Ember" }).seed === 42)
ok("style wins over a mismatched entry", C.resolve("terrain", { entry: "Flow Rose" }).style === "terrain")
ok("speed 0 allowed (static)", C.resolve("field", { speed: 0 }).speed === 0)

// 2. qsb freshness (only this port's shaders; tools/build-shaders.sh --check covers all of them)
const qsb = "/usr/lib/qt6/bin/qsb"
if (existsSync(qsb)) {
    const tmp = mkdtempSync(join(tmpdir(), "pen-wall-qsb-"))
    try {
        for (const s of C.STYLES) {
            const f = join(root, "components/shaders/wall-" + s + ".frag"), out = join(tmp, s + ".qsb")
            const r = spawnSync(qsb, ["--glsl", "100 es,120,150", "--hlsl", "50", "--msl", "12", "-o", out, f], { encoding: "utf8" })
            ok("wall-" + s + ".frag compiles and its .qsb is fresh", r.status === 0 && existsSync(f + ".qsb") && Buffer.compare(readFileSync(out), readFileSync(f + ".qsb")) === 0, r.stdout + r.stderr)
        }
    } finally { rmSync(tmp, { recursive: true, force: true }) }
} else console.log("SKIP qsb freshness (qt6-shadertools missing)")

// 2b. every wall-*.frag shares one uniform block (lens / pulse included)
{
    const block = s => (readFileSync(join(root, "components/shaders/wall-" + s + ".frag"), "utf8").match(/uniform buf \{[\s\S]*?\};/) || [""])[0]
    const ref = block("faultline")
    ok("faultline declares the lens and pulse uniforms", /vec4 lens;/.test(ref) && /vec4 pulse;/.test(ref))
    for (const s of C.STYLES) ok("wall-" + s + ".frag uniform block matches faultline's", block(s) === ref)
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
    readonly property var styles: ${JSON.stringify(Array.from(C.STYLES))}
    property int waited: 0
    readonly property string shots: ${JSON.stringify(shots)}
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    FloatingWindow {
        implicitWidth: 780; implicitHeight: 580; visible: true      // the offscreen screen is 800x600: keep every item on it
        Grid {
            columns: 3
            Repeater {
                id: rep
                model: root.styles
                ProceduralWallpaperContent {
                    required property string modelData
                    width: 256; height: 144
                    choice: modelData
                    params: modelData === "grid" ? ({ hue: "signal" }) : null
                }
            }
        }
        ProceduralWallpaperContent { id: named; y: 440; width: 256; height: 120; choice: "Overcast Route" }
        ProceduralWallpaperContent { id: off; x: 270; y: 440; width: 100; height: 60; choice: "" }
        // Faultline skin imprint: a fake window block pressed into the dot field
        Item { id: fakeWins; width: 256; height: 120; visible: false
               Rectangle { x: 120; y: 10; width: 110; height: 90; radius: 8; color: "white" } }
        ProceduralWallpaperContent { id: imp; x: 400; y: 440; width: 256; height: 120; choice: "faultline"; imprintItem: fakeWins }
        // Faultline pointer lens (pointer inside, right of centre) + a ripple fired 1 s in; a grid twin must ignore pulse()
        ProceduralWallpaperContent { id: lensed; x: 520; y: 300; width: 256; height: 120; choice: "faultline"
                                     pointer: Qt.point(0.7, 0.45); pointerInside: true }
        ProceduralWallpaperContent { id: flat; x: 680; y: 440; width: 90; height: 60; choice: "grid" }
        Timer { interval: 1000; running: true; onTriggered: { lensed.pulse(-1); flat.pulse(1) } }
        // screenshots: one bigger item stepping through the styles (PEN_WALL_SHOTS)
        ProceduralWallpaperContent { id: big; x: 0; y: 0; z: 1; width: 768; height: 432; visible: root.shots !== ""; choice: "" }
        // give the scene graph 1.5 s to build and run every shader, then check
        Timer {
            interval: 250; running: true; repeat: true
            onTriggered: {
                root.waited += 250
                if (root.waited < 1500) return
                stop()
                console.log("CHECK_INFO checked after " + root.waited + " ms")
                for (let i = 0; i < rep.count; i++) {
                    const it = rep.itemAt(i)
                    if (!it.config || it.config.style !== root.styles[i]) { root.fail("config " + root.styles[i]); return }
                    if (it.failed || it.shaderLog.toLowerCase().indexOf("error") >= 0) { root.fail("shader failed: " + root.styles[i] + " " + it.shaderLog + " api=" + GraphicsInfo.api); return }
                    if (!(it.time > 0.5)) { root.fail("time did not advance: " + root.styles[i] + " " + it.time); return }
                }
                if (named.failed || named.config.style !== "terrain") { root.fail("named entry"); return }
                if (imp.failed || imp.shaderLog.toLowerCase().indexOf("error") >= 0) { root.fail("imprint: " + imp.shaderLog); return }
                if (off.config !== null || off.animating) { root.fail("off still drawing"); return }
                if (lensed.failed || lensed.shaderLog.toLowerCase().indexOf("error") >= 0) { root.fail("lens shader: " + lensed.shaderLog); return }
                if (!lensed.interactive) { root.fail("faultline not interactive"); return }
                if (!(lensed.lensStrength > 0.9) || Math.abs(lensed.lensX - 0.7) > 0.05 || Math.abs(lensed.lensY - 0.45) > 0.05) { root.fail("lens did not ease in: " + lensed.lensStrength + " " + lensed.lensX + "," + lensed.lensY); return }
                if (!(lensed.pulsePhase > 0.1 && lensed.pulsePhase < 1) || !(lensed.pulseStrength > 0) || lensed.pulseDir !== -1) { root.fail("ripple not running: " + lensed.pulsePhase + " " + lensed.pulseStrength); return }
                if (flat.interactive || flat.pulsePhase !== 1 || flat.pulseStrength !== 0) { root.fail("grid style reacted to pulse()"); return }
                if (imp.lensStrength !== 0 || imp.pulseStrength !== 0) { root.fail("lens without a pointer"); return }
                console.log("CHECK_INFO lens " + lensed.lensStrength.toFixed(3) + " pulse " + lensed.pulsePhase.toFixed(3))
                if (root.shots) { imp.grabToImage(r => r.saveToFile(root.shots + "/wall-faultline-imprint.png")); lensed.grabToImage(r => r.saveToFile(root.shots + "/wall-faultline-lens.png")); shot(0); return }
                console.log("CHECK_OK pen-wall"); Qt.quit()
            }
        }
    }
    property int shotIndex: -1
    function shot(i) {
        if (i >= root.styles.length) { console.log("CHECK_OK pen-wall"); Qt.quit(); return }
        root.shotIndex = i
        big.choice = root.styles[i]
        shotTimer.start()
    }
    Timer {
        id: shotTimer; interval: 1500
        onTriggered: big.grabToImage(r => { r.saveToFile(root.shots + "/wall-" + root.styles[root.shotIndex] + ".png"); root.shot(root.shotIndex + 1) })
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
    ok("offscreen: " + C.STYLES.length + " styles + named entry mount, compile and animate, zero warnings", out.includes("CHECK_OK pen-wall") && !out.includes("CHECK_FAIL") && bad.length === 0,
       { status: res.status, bad, tail: out.split("\n").slice(-20) })
    if (process.env.PEN_WALL_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
