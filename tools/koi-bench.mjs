#!/usr/bin/env node
// koi-bench — how fast the Koi pond wallpaper runs (modules/wallpaper/koi). Two parts:
//   1) the worker's pipeline in the QML engine (Qt's qml tool; node's V8 runs it ~40x faster, so it would mislead) at
//      1920x1080 with 9 koi, per phase in ms: the GPU path (simulate, spines, overlay) and the Canvas path (stride 1 and 2);
//   2) offscreen Quickshell: a real 1920x1080 pond (worker thread + both Canvases), reporting the worker's own per-phase
//      ms (QML engine), the GUI paint time per frame (avg / p95), the frames it showed per second and the CPU each
//      thread used (from /proc), as % of one core.
// Usage: node tools/koi-bench.mjs [--engine-only] [--seconds 10] [--fps 30] [--count 9] [--software] [--shot file.png]
//   --software  the software scene graph (no ShaderEffect), so the Canvas replay path; --shot saves the pond at the end;
//   --events    a cat paw, food and a startle every 1.5 s (the busy path: rings, wake, drops, food on the overlay)
// Never touches the live shell: its own XDG_RUNTIME_DIR, HOME and offscreen platform, like pen-wall-check.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync, readdirSync, existsSync } from "node:fs"
import { spawn, spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const arg = (k, d) => { const i = process.argv.indexOf(k); return i > 0 ? Number(process.argv[i + 1]) : d }
const SECONDS = arg("--seconds", 10), FPS = arg("--fps", 0), COUNT = arg("--count", 9)
const W = 1920, H = 1080, SOFT = process.argv.includes("--software")
const EVENTS = process.argv.includes("--events")
const SHOT = process.argv.includes("--shot") ? process.argv[process.argv.indexOf("--shot") + 1] : ""
const ctx = vm.createContext({})
vm.runInContext(readFileSync(join(root, "modules/wallpaper/ProceduralCatalog.js"), "utf8").replace(/^\.pragma.*$/m, ""), ctx)
const cfg = ctx.resolve("koi", { count: COUNT })
const fps = FPS || cfg.fps

// 1. the worker's pipeline in the QML engine (Qt's qml tool, offscreen, one thread), both paths, 9 koi at 1920x1080
{
    const kd = join(root, "modules/wallpaper/koi/"), qml = "/usr/lib/qt6/bin/qml"
    const tdir = mkdtempSync(join(tmpdir(), "koi-bench-qv4-"))
    try {
        writeFileSync(join(tdir, "bench.qml"), `import QtQuick
import "file://${kd}KoiEngine.mjs" as KE
import "file://${kd}KoiRaster.mjs" as KR
import "file://${kd}KoiScene.mjs" as KS
import "file://${kd}KoiPaint.mjs" as KP
import "file://${kd}KoiGpu.mjs" as KG
import "file://${join(root, "modules/wallpaper/ProceduralCatalog.js")}" as C
Item {
    Component.onCompleted: {
        const cfg = C.resolve("koi", { count: ${COUNT} }), fps = ${fps}, N = 150
        function pond() { const p = KE.create({ most: cfg.koi.count }); KE.resize(p, ${W}, ${H}, 10, 13); p.P = KP.palette([18, 20, 24], [230, 230, 228], true, cfg.koi); KE.reset(p); return p }
        function run(name, p, tick) {
            for (let i = 0; i < 30; i++) tick(p, [0, 0, 0, 0, 0])
            const s = [0, 0, 0, 0, 0]
            for (let i = 0; i < N; i++) tick(p, s)
            console.warn("BENCH " + name + ": simulate " + (s[1] / N).toFixed(2) + "  raster/spines " + (s[2] / N).toFixed(2) + "  water " + (s[3] / N).toFixed(2) + "  encode " + (s[4] / N).toFixed(2) + "  total " + ((s[1] + s[2] + s[3] + s[4]) / N).toFixed(2) + " ms/tick")
        }
        run("GPU path @" + fps + " fps ", pond(), (p, s) => {
            let a = Date.now(); KE.advance(p, 1 / fps); s[1] += Date.now() - a
            a = Date.now(); KG.koi(p); if (p.rings.length) KG.rings(p); s[2] += Date.now() - a
            a = Date.now(); KR.frame(p, 1, true); KS.encode(p, true); s[4] += Date.now() - a })
        for (const st of [1, 2]) run("Canvas path stride " + st, pond(), (p, s) => {
            let a = Date.now(); KE.advance(p, 1 / fps); s[1] += Date.now() - a
            a = Date.now(); KR.frame(p, st); s[2] += Date.now() - a
            a = Date.now(); KS.waterStep(p, Math.ceil(p.rows / Math.max(1, Math.round(fps / 3)))); s[3] += Date.now() - a
            a = Date.now(); KS.encode(p); s[4] += Date.now() - a })
        Qt.quit()
    }
}
`)
        const r = existsSync(qml) ? spawnSync(qml, ["-platform", "offscreen", join(tdir, "bench.qml")], { encoding: "utf8", timeout: 120000, env: Object.assign({}, process.env, { QT_FORCE_STDERR_LOGGING: "1" }) }) : null
        const lines = r ? (r.stdout + r.stderr).split("\n").filter(l => l.includes("BENCH ")) : []
        if (lines.length) for (const l of lines) console.log("qv4   " + W + "x" + H + " " + cfg.koi.count + " koi, " + l.slice(l.indexOf("BENCH ") + 6))
        else console.log("qv4   SKIP (Qt's qml tool missing or failed)" + (r ? "\n" + (r.stdout + r.stderr).slice(-600) : ""))
    } finally { rmSync(tdir, { recursive: true, force: true }) }
}
if (process.argv.includes("--engine-only")) process.exit(0)

// 2. offscreen Quickshell
const dir = mkdtempSync(join(tmpdir(), "koi-bench-"))
const cpuOf = pid => {
    const out = {}
    for (const t of readdirSync("/proc/" + pid + "/task")) {
        try {
            const s = readFileSync("/proc/" + pid + "/task/" + t + "/stat", "utf8"), r = s.slice(s.lastIndexOf(")") + 2).split(" ")
            const name = s.slice(s.indexOf("(") + 1, s.lastIndexOf(")"))
            out[t] = { name, ticks: Number(r[11]) + Number(r[12]) }
        } catch (e) { /* thread gone */ }
    }
    return out
}
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    const WARM = 3000, RUN = SECONDS * 1000
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.modules.wallpaper

ShellRoot {
    id: root
    settings.watchFiles: false
    property var pond: null
    property int frames: 0
    property var paint: []
    property var ph: [0, 0, 0, 0]
    property real wtot: 0
    property int wn: 0
    property bool on: false
    FloatingWindow {
        implicitWidth: ${W}; implicitHeight: ${H}; visible: true
        ProceduralWallpaperContent { id: koi; width: ${W}; height: ${H}; choice: "koi"; tag: "bench"; params: ({ count: ${COUNT}, fps: ${fps} }) }
    }
    Connections {
        target: root.pond
        function onFrameChanged() {
            if (!root.on) return
            root.frames++
            root.wtot += root.pond.workerMs; root.wn++
            const p = root.pond.workerPhases
            if (p) for (let k = 0; k < 4; k++) root.ph[k] += p[k]
        }
        function onPainted(ms) { if (root.on) root.paint.push(ms) }
    }
    property int ev: 0
    Timer { interval: 1500; repeat: true; running: ${EVENTS}; onTriggered: {
        root.ev++
        const x = 300 + (root.ev * 523) % 1300, y = 200 + (root.ev * 331) % 700
        if (root.ev % 3 === 0) koi.paw(x, y); else if (root.ev % 3 === 1) koi.feed(x, y); else koi.pulse(-1) } }
    Timer { interval: ${WARM}; running: true; onTriggered: {
        for (const c of koi.children) if (c.item && c.item.workerMs !== undefined) root.pond = c.item
        if (!root.pond || !root.pond.ready) { console.log("BENCH_FAIL pond not ready"); Qt.quit(); return }
        root.on = true; console.log("BENCH_START") } }
    Timer { interval: ${WARM + RUN}; running: true; onTriggered: {
        console.log("BENCH_RESULT " + JSON.stringify({ frames: root.frames, worker: root.wn ? root.wtot / root.wn : 0, ph: root.ph.map(v => root.wn ? v / root.wn : 0), paint: root.paint, gpu: root.pond.gpu }))
        if (${JSON.stringify(SHOT)}) koi.grabToImage(r => { r.saveToFile(${JSON.stringify(SHOT)}); Qt.quit() }); else Qt.quit() } }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", QT_QUICK_BACKEND: SOFT ? "software" : "rhi", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    const child = spawn("quickshell", ["-p", shellDir], { env })
    let out = "", a = null, b = null, tA = 0
    const grab = () => { try { return cpuOf(child.pid) } catch (e) { return null } }
    child.stdout.on("data", d => { out += d; if (!a && out.includes("BENCH_START")) { a = grab(); tA = Date.now() } })
    child.stderr.on("data", d => { out += d; if (!a && out.includes("BENCH_START")) { a = grab(); tA = Date.now() } })
    const timer = setInterval(() => { if (a && Date.now() - tA >= RUN - 300) { b = b || grab() } }, 100)
    const tB = await new Promise(res => { const kill = setTimeout(() => child.kill(), WARM + RUN + 20000); child.on("exit", () => { clearTimeout(kill); clearInterval(timer); res(Date.now()) }) })
    const m = out.match(/BENCH_RESULT (.*)/)
    if (process.env.KOI_BENCH_LOG) console.log(out.split("\n").filter(l => /WARN|ERROR/.test(l)).join("\n"))
    if (!m || !a || !b) { console.log("qs    FAILED\n" + out.split("\n").filter(l => /WARN|ERROR|BENCH/.test(l)).slice(-20).join("\n")); process.exit(1) }
    const r = JSON.parse(m[1]), secs = RUN / 1000, hz = 100
    const pt = r.paint.slice().sort((x, y) => x - y), avg = pt.reduce((x, y) => x + y, 0) / Math.max(1, pt.length)
    const threads = {}
    let all = 0
    for (const id in b) {
        const d = (b[id].ticks - (a[id] ? a[id].ticks : 0)) / hz / ((RUN - 300) / 1000) * 100
        all += d
        const n = id === String(child.pid) ? "main(GUI)" : b[id].name
        threads[n] = (threads[n] || 0) + d
    }
    const f = x => x.toFixed(1)
    console.log("qs    " + (r.gpu ? "GPU path" : "Canvas path") + "; worker (QML engine) " + f(r.worker) + " ms/tick: sim " + f(r.ph[0]) + "  raster " + f(r.ph[1]) + "  water " + f(r.ph[2]) + "  encode " + f(r.ph[3]))
    console.log("qs    shown " + f(r.frames / secs) + " fps (asked " + fps + ");  GUI life paint avg " + f(avg) + " ms, p95 " + (pt[Math.floor(pt.length * 0.95)] || 0) + " ms, max " + (pt[pt.length - 1] || 0)
                + " ms, frames > 8 ms: " + pt.filter(x => x > 8).length + "/" + pt.length)
    console.log("qs    CPU % of one core: total " + f(all) + "  " + Object.entries(threads).filter(e => e[1] >= 0.5).sort((x, y) => y[1] - x[1]).map(e => e[0] + " " + f(e[1])).join("  "))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
