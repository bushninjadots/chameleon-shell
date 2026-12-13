#!/usr/bin/env node
// notes-side-ink-check — the Notes Side's ink grains (Inkform motion plan, Task 1): modules/notes/SideInkLogic.js (spawn
// counts, the cap, fading to dead, determinism with a seed, the close stream reaching the edge, painting) and an isolated
// offscreen Quickshell for SideInk + NotesSideFrame: the layer idles at rest (no FrameAnimation, no Canvas), an open
// sprays grains that all die, a close streams them back, reduced motion spawns nothing, and the one-time pad seed.
// Run: node tools/notes-side-ink-check.mjs   (DBG=1 prints the shell's log)
import assert from "node:assert/strict"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync, existsSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = f => readFileSync(join(root, f), "utf8")
const strip = src => src.replace(/^\.(pragma|import)\b.*$/gm, "")
const L = {}
vm.runInNewContext(strip(read("modules/notes/SideInkLogic.js"))
    + "\n;Object.assign(L, { CAP, spawnLine, spawnBurst, spawnFromText, spawnStream, spawnFlight, step, alive, merge, alpha, paint })", { L, Math })
const j = v => JSON.parse(JSON.stringify(v))
let passed = 0
const check = (name, fn) => { fn(); passed++; console.log("PASS " + name) }
const run = (ps, secs, dt = 1 / 120) => { for (let t = 0; t < secs; t += dt) ps = L.step(ps, dt); return ps }

check("spawn-counts-and-cap", () => {
    assert.equal(L.spawnLine({ x: 10, y: 20, len: 300, dir: 1 }, 40, 7).length, 40)
    assert.equal(L.spawnBurst({ x: 0, y: 0, w: 50, h: 20 }, 12, 7).length, 12)
    assert.equal(L.spawnFromText({ x: 0, y: 0, w: 80, h: 16 }, null, 30, 7).length, 30)
    assert.equal(L.spawnStream({ x: 0, y: 0, w: 300, h: 500 }, 0, 50, 7).length, 50)
    assert.equal(L.spawnLine({ x: 0, y: 0, len: 10, dir: 1 }, 5000, 1).length, L.CAP, "one spawn never exceeds the cap")
    assert.equal(L.spawnBurst({ x: 0, y: 0, w: 5, h: 5 }, 0, 1).length, 0)
    assert.equal(L.spawnBurst({ x: 0, y: 0, w: 5, h: 5 }, -3, 1).length, 0)
    assert.equal(L.spawnBurst({ x: 0, y: 0, w: 5, h: 5 }, 10, 1, 0).length, 0, "life scale 0 (reduced motion): nothing")
    const ps = L.merge(L.spawnBurst({ x: 0, y: 0, w: 5, h: 5 }, 200, 1), L.spawnBurst({ x: 100, y: 0, w: 5, h: 5 }, 200, 2))
    assert.equal(ps.length, L.CAP, "merge holds the cap")
    assert.ok(ps[ps.length - 1].x >= 90, "the newest grains are kept")
    assert.equal(ps.filter(p => p.x < 50).length, L.CAP - 200, "the oldest go first")
    assert.equal(L.merge([], L.spawnBurst({ x: 0, y: 0, w: 5, h: 5 }, 9, 1), 4).length, 4, "a smaller cap")
})

check("spawn-places-grains-where-asked", () => {
    for (const p of L.spawnLine({ x: 100, y: 50, len: 400, dir: -1 }, 80, 3)) {
        assert.ok(Math.abs(p.x - 100) <= 2 && p.y >= 50 && p.y <= 450, "on the line " + p.x + "," + p.y)
        assert.ok(p.vx < 0, "drifts the line's way")
    }
    assert.ok(L.spawnLine({ x: 100, y: 50, len: 400, dir: 1 }, 20, 3).every(p => p.vx > 0))
    for (const p of L.spawnBurst({ x: 10, y: 20, w: 30, h: 40 }, 50, 4)) assert.ok(p.x >= 10 && p.x <= 40 && p.y >= 20 && p.y <= 60)
    const mask = [[5, 5], [6, 5], [7, 6], [30, 9]]
    for (const p of L.spawnFromText({ x: 0, y: 0, w: 40, h: 12 }, mask, 12, 5))
        assert.ok(mask.some(m => Math.abs(m[0] - p.x) <= 1 && Math.abs(m[1] - p.y) <= 1), "from the glyph mask " + p.x + "," + p.y)
    for (const p of L.spawnFromText({ x: 0, y: 0, w: 40, h: 12 }, [], 12, 5)) assert.ok(p.x >= 0 && p.x <= 40 && p.y >= 0 && p.y <= 12, "no mask: the rect")
    for (const p of [...L.spawnBurst({ x: 0, y: 0, w: 9, h: 9 }, 40, 6), ...L.spawnLine({ x: 0, y: 0, len: 9, dir: 1 }, 40, 6)]) {
        assert.ok(p.size >= 1.6 && p.size <= 3.0, "stronger grains, 1.6-3.0 px: " + p.size)
        assert.ok(p.a0 >= 0.7 && p.a0 <= 1.0, "strong ink, alpha 0.7-1.0: " + p.a0)
        assert.ok(p.life > 0 && p.life <= 0.7, "short-lived " + p.life)
    }
})

check("fades-to-dead", () => {
    let ps = L.merge(L.spawnLine({ x: 0, y: 0, len: 600, dir: 1 }, 150, 9), L.spawnBurst({ x: 0, y: 0, w: 50, h: 50 }, 60, 9))
    ps = L.merge(ps, L.spawnStream({ x: 0, y: 0, w: 300, h: 600 }, 0, 80, 9))
    assert.ok(L.alive(ps))
    const p0 = ps[0], a = []
    for (let i = 0; i < 30; i++) { a.push(L.alpha(p0)); ps = L.step(ps, 1 / 120) }
    for (let i = 1; i < a.length; i++) assert.ok(a[i] <= a[i - 1] + 1e-9, "alpha never rises")
    ps = run(ps, 0.75)
    assert.equal(ps.length, 0, "every grain dead within its life")
    assert.equal(L.alive(ps), false)
    assert.equal(L.alive([]), false)
    assert.equal(L.alive(null), false)
    assert.equal(L.step(null, 0.01).length, 0)
})

check("text-cover-under-500ms", () => {
    // typing shed (caret) and text clouds: gone within ~500 ms so they never sit over readable text longer
    let ps = L.merge(L.spawnBurst({ x: 0, y: 0, w: 2, h: 16 }, 6, 2), L.spawnFromText({ x: 0, y: 0, w: 80, h: 16 }, null, 60, 2))
    assert.equal(run(ps, 0.5).length, 0)
})

check("text-effects-under-500ms-at-any-speed", () => {
    // caret shed, text clouds, flights and tick bursts sit over text: their lives stay short even on the slowest speed preset
    for (const k of [1, 1.4, 3]) {
        const mask = [[0, 0], [20, 4], [40, 8]]
        let ps = L.merge(L.spawnBurst({ x: 0, y: 0, w: 2, h: 16 }, 6, 2, k), L.spawnFromText({ x: 0, y: 0, w: 80, h: 16 }, null, 60, 2, k))
        ps = L.merge(ps, L.spawnFlight({ x: 0, y: 0, w: 80, h: 16 }, mask, { dx: 10, dy: 200 }, 60, 3, k))
        ps = L.merge(ps, L.spawnBurst({ x: 0, y: 0, w: 200, h: 38 }, 40, 4, k))
        assert.ok(ps.every(p => p.life <= 0.5), "k=" + k + ": a life over 0.5 s")
        assert.equal(run(ps, 0.5).length, 0, "k=" + k)
    }
    // the open spray and the close stream drift over the unfolding content too: the same cap
    for (const k of [1, 1.4, 3]) {
        const ps = L.merge(L.spawnLine({ x: 0, y: 0, len: 300, dir: 1 }, 120, 5, k), L.spawnStream({ x: 0, y: 0, w: 300, h: 600 }, 0, 90, 5, k))
        assert.ok(ps.every(p => p.life <= 0.5), "open/close k=" + k + ": a life over 0.5 s")
        assert.equal(run(ps, 0.5).length, 0)
    }
    assert.ok(L.spawnLine({ x: 0, y: 0, len: 300, dir: 1 }, 50, 5, 0.5).every(p => p.life <= 0.25), "a fast preset still shortens them")
})

check("flight-lands-on-the-row", () => {
    const mask = [[10, 20], [14, 22], [30, 24], [52, 21]], to = { dx: 6, dy: 140 }
    const ps = L.spawnFlight({ x: 0, y: 10, w: 80, h: 20 }, mask, to, 40, 8)
    assert.equal(ps.length, 40)
    assert.equal(L.spawnFlight({ x: 0, y: 10, w: 80, h: 20 }, mask, to, 40, 8, 0).length, 0, "reduced motion: none")
    for (const p of ps) {
        assert.ok(p.life <= 0.4, "lands within ~400 ms: " + p.life)
        assert.ok(mask.some(m => Math.abs(m[0] - p.x) <= 1 && Math.abs(m[1] - p.y) <= 1), "starts on a glyph")
        const [mid] = L.step([Object.assign({}, p)], p.life * 0.5), [end] = L.step([Object.assign({}, p)], p.life * 0.98)
        assert.ok(Math.abs(mid.y - (p.y + to.dy / 2)) <= to.dy * 0.1, "eases in and out: halfway at half-life " + mid.y)
        assert.ok(Math.abs(end.x - (p.x + to.dx)) <= 1.5 && Math.abs(end.y - (p.y + to.dy)) <= 1.5, "lands on its glyph in the row")
        assert.ok(L.alpha(end) < 0.1 * p.a0, "and has faded into the crisp text")
    }
    // no mask: the rect flies
    for (const p of L.spawnFlight({ x: 0, y: 10, w: 80, h: 20 }, [], to, 10, 8)) assert.ok(p.x >= 0 && p.x <= 80 && p.y >= 10 && p.y <= 30)
})

check("deterministic-with-seed", () => {
    const a = j(run(L.spawnLine({ x: 0, y: 0, len: 300, dir: 1 }, 50, 42), 0.2))
    const b = j(run(L.spawnLine({ x: 0, y: 0, len: 300, dir: 1 }, 50, 42), 0.2))
    assert.deepEqual(a, b)
    assert.notDeepEqual(j(L.spawnLine({ x: 0, y: 0, len: 300, dir: 1 }, 50, 43)), j(L.spawnLine({ x: 0, y: 0, len: 300, dir: 1 }, 50, 42)))
})

check("stream-flows-back-into-the-edge", () => {
    const ps = L.spawnStream({ x: 100, y: 0, w: 300, h: 600 }, 100, 60, 11)
    for (const p of ps) {
        const from = Math.abs(p.x - 100), [q] = L.step([Object.assign({}, p)], p.life * 0.98)
        assert.ok(q && Math.abs(q.x - 100) <= Math.max(3, from * 0.08), "near the edge line at the end of its life: " + q.x + " from " + p.x)
        assert.ok(L.alpha(q) < 0.1 * p.a0, "and nearly faded")
    }
})

check("paint-one-rect-per-grain-from-the-ramp", () => {
    const ramp = []; for (let i = 0; i <= 100; i++) ramp.push("rgba(1,2,3," + i / 100 + ")")
    const calls = [], c = { fillStyle: "", fillRect(x, y, w, h) { calls.push([this.fillStyle, x, y, w, h]) } }
    const ps = L.spawnBurst({ x: 0, y: 0, w: 20, h: 20 }, 25, 3)
    L.paint(c, ps, ramp)
    assert.equal(calls.length, 25)
    assert.ok(calls.every(k => ramp.includes(k[0]) && k[3] > 0 && k[3] === k[4]))
    L.paint(c, [], ramp)
    assert.equal(calls.length, 25)
})

// ── offscreen: SideInk inside NotesSideFrame ──
const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) { console.error("[!] quickshell/qs not found"); process.exit(3) }
const frameSrc = read("modules/notes/NotesSideFrame.qml"), inkSrc = read("modules/notes/SideInk.qml")
for (const [f, src, max] of [["NotesSideFrame.qml", frameSrc, 350], ["SideInk.qml", inkSrc, 350], ["SideInkLogic.js", read("modules/notes/SideInkLogic.js"), 480]])
    assert.ok(src.split("\n").length <= max, f + " over " + max + " lines")
assert.match(inkSrc, /FrameAnimation \{\s*id: clock\s*running: ink\.running && ink\.live/, "the frame clock runs only while grains live")
assert.match(frameSrc, /inkLive: !Theme\.reducedMotion && \(shown \|\| closeAnim\.running \|\| _fading\)/, "ink gated on shown (or the withdraw) and reduced motion")
const dir = mkdtempSync(join(tmpdir(), "cham-notes-ink-"))
try {
    const homeDir = join(dir, "home"), binDir = join(dir, "bin"), runDir = join(dir, "run"), shellDir = join(dir, "shell"), stateDir = join(dir, "state")
    for (const d of [join(homeDir, ".config"), join(homeDir, ".cache"), binDir, runDir, join(shellDir, "tools"), stateDir]) mkdirSync(d, { recursive: true, mode: 0o700 })
    for (const d of ["services", "components", "presets", "modules"]) symlinkSync(join(root, d), join(shellDir, d))
    writeFileSync(join(binDir, "hyprctl"), "#!/bin/sh\nexit 0\n", { mode: 0o755 })
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.notes

ShellRoot {
    id: root
    settings.watchFiles: false
    property int phase: 0
    property int ticks: 0
    property int mark: 0
    property bool ovOpen: false
    property int maxCount: 0
    property int closedCount: 0
    property int countAtClose: -1
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    function at(n) { return root.ticks - root.mark >= n }
    function next() { root.mark = root.ticks; root.phase++ }
    function idle(g) { return g.count === 0 && !g.running && !g.clock.running && !g.canvas.visible }
    FloatingWindow {
        implicitWidth: 1920; implicitHeight: 1080; visible: true
        NotesSideFrame {
            id: f
            anchors.fill: parent
            screenRect: ({ x: 8, y: 0, w: 1904, h: 1072, top: 48 })
            targetRectOverride: ({ x: 100, y: 100, w: 800, h: 600 })
            open: root.ovOpen
            onClosed: { root.closedCount++; root.countAtClose = f.grains._count }
        }
    }
    Timer {
        interval: 20; repeat: true; running: true
        onTriggered: {
            if (++root.ticks > 600) return root.fail("timed out in phase " + root.phase)
            const g = f.grains
            root.maxCount = Math.max(root.maxCount, g.count)
            if (g.count > 300) return root.fail("over the cap: " + g.count)
            switch (root.phase) {
            case 0:   // closed, at rest: nothing alive, no frame clock, no canvas
                if (!ShellState.themeLoaded || !root.at(5)) return
                if (Theme.animMs(1000) <= 0) return root.fail("motion off in the harness: nothing to test")
                if (!root.idle(g) || g.live) return root.fail("not idle while closed")
                g.burst({ x: 0, y: 0, w: 10, h: 10 }, 20)
                if (g.count !== 0) return root.fail("spawned while not shown")
                root.ovOpen = true
                root.next()
                break
            case 1:   // the open sprays grains into the panel
                if (f.unfoldT < 1) return
                if (root.maxCount < 60) return root.fail("open sprayed too few grains: " + root.maxCount)
                root.next()
                break
            case 2:   // open, at rest: every grain dead within ~0.6 s, then nothing runs
                if (!root.idle(g)) { if (root.at(50)) root.fail("still running at rest: " + g.count); return }
                // the API Task 2 uses: each returns at once, all die
                g.caret(40, 60, 16); const c1 = g.count
                g.burst({ x: 50, y: 50, w: 200, h: 20 }, 30); const c2 = g.count
                g.line(48, 24, 300, 1); const c3 = g.count
                g.fromText({ x: 60, y: 80, w: 300, h: 28 }, "buy milk", Qt.font({ family: Theme.fontBody, pixelSize: Theme.sizeMd })); const c4 = g.count
                if (g._mask({ x: 60, y: 80, w: 300, h: 28 }, "buy milk", Qt.font({ family: Theme.fontBody, pixelSize: Theme.sizeMd })).length < 20) return root.fail("fromText sampled no glyphs")
                if (!g.clock.running || !g.canvas.visible) return root.fail("grains alive but the clock / canvas are off")
                if (c1 !== 12 || c2 !== 42 || c3 <= c2 || c4 < c3 + 32) return root.fail("API counts " + [c1, c2, c3, c4])
                if (!g.running) return root.fail("not running with grains alive")
                // default densities, measured one effect at a time (each under the cap)
                g.clear(); g.line(48, 24, 300, 1); const d1 = g.count
                g.clear(); g.burst({ x: 50, y: 50, w: 200, h: 20 }); const d2 = g.count
                g.clear(); g.stream({ x: 0, y: 0, w: 300, h: 500 }, 0); const d3 = g.count
                g.clear(); g.line(48, 24, 2000, 1); const d4 = g.count
                if (d1 !== 132 || d2 !== 48 || d3 !== 180 || d4 !== 300) return root.fail("default densities " + [d1, d2, d3, d4])
                g.clear(); g.line(48, 24, 300, 1)
                root.next()
                break
            case 3:
                if (!root.idle(g)) { if (root.at(50)) root.fail("API grains did not die: " + g.count); return }
                root.maxCount = 0
                root.ovOpen = false
                root.next()
                break
            case 4:   // the close streams grains back into the line, then the layer idles
                if (root.closedCount < 1) return
                if (root.maxCount < 30) return root.fail("close streamed too few grains: " + root.maxCount)
                if (!root.idle(g)) { if (root.at(40)) root.fail("still running after the close: " + g.count); return }
                root.ovOpen = true
                root.next()
                break
            case 5: {   // closing mid-open keeps the grains in flight (they stream and fade), and closed() waits for them
                if (f.crawlT < 0.3 || g.count < 10) { if (root.at(40)) root.fail("mid-open spray never came: " + g.count); return }
                const before = g.count
                root.ovOpen = false
                if (g.count < before) return root.fail("closing mid-open cleared the grains: " + before + " -> " + g.count)
                root.next()
                break
            }
            case 6:
                if (root.at(1) && root.ticks - root.mark === 1 && g.count === 0) return root.fail("the grains were dropped right after the close")
                if (root.closedCount < 2) { if (root.at(60)) root.fail("the mid-open close never finished"); return }
                if (root.countAtClose !== 0) return root.fail("closed() while grains were alive: " + root.countAtClose)
                if (!root.idle(g)) { if (root.at(40)) root.fail("not idle after the mid-open close"); return }
                // rapid toggling mid-effect: no stuck grains
                root.ovOpen = true
                root.next()
                break
            case 7:
                if (!root.at(4)) return
                root.ovOpen = false
                root.next()
                break
            case 8:
                if (!root.at(3)) return
                root.ovOpen = true
                root.next()
                break
            case 9:
                if (f.unfoldT < 1 || !root.idle(g)) { if (root.at(80)) root.fail("toggling left grains: " + g.count + " " + f.unfoldT); return }
                ShellState.set("theme", "reducedMotion", true)
                root.ovOpen = false
                root.next()
                break
            case 10:   // reduced motion: no grains on close or open, none from the API
                if (g.count !== 0 || g.live) return root.fail("grains with reduced motion: " + g.count)
                if (root.closedCount < 3) return
                root.maxCount = 0
                root.ovOpen = true
                root.next()
                break
            case 11:
                g.burst({ x: 0, y: 0, w: 10, h: 10 }, 20)
                if (root.maxCount !== 0 || g.count !== 0) return root.fail("grains with reduced motion: " + root.maxCount)
                if (f.unfoldT < 1) return
                console.log("CHECK_PASS")
                Qt.quit()
            }
        }
    }
}
`)
    const env = { ...process.env, HOME: homeDir, XDG_CONFIG_HOME: join(homeDir, ".config"), XDG_CACHE_HOME: join(homeDir, ".cache"),
        XDG_STATE_HOME: join(homeDir, ".local/state"), XDG_RUNTIME_DIR: runDir, QT_QPA_PLATFORM: "offscreen",
        CHAMELEON_STATE_DIR: stateDir, PATH: binDir + ":" + (process.env.PATH || "") }
    for (const k of ["WAYLAND_DISPLAY", "DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE", "DBUS_SESSION_BUS_ADDRESS"]) delete env[k]
    const r = spawnSync(qsBin, ["--no-color", "-p", shellDir], { env, encoding: "utf8", timeout: 30000, killSignal: "SIGKILL" })
    const out = (r.stdout || "") + (r.stderr || "")
    if (process.env.DBG) console.log(out)
    const bad = out.split(/\r?\n/).filter(l => /TypeError|ReferenceError|SyntaxError|is not a type|Binding loop|Cannot assign|Unable to assign|CHECK_FAIL|(SideInk|NotesSide).*(Error|error|WARN)/.test(l))
    assert.ok(r.status === 0 && !bad.length && out.includes("CHECK_PASS"), "offscreen: code=" + r.status + " " + ([...new Set(bad)].slice(0, 8).join(" ; ") || out.slice(-2000)))
    passed++
    console.log("PASS offscreen: idle while closed and at rest (no frame clock, no canvas), the open sprays and the close streams then idle, a close mid-open keeps its grains and closed() waits for them, the API (caret / burst / line / fromText) returns at once and its grains die, rapid toggling leaves none, reduced motion spawns none, never over the cap")
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log("notes-side-ink-check: " + passed + " passed")
