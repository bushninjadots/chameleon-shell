#!/usr/bin/env node
// cybergirl-check — cases for modules/sleeper/Cybergirl.js (how the smoking girl gathers, smokes, comes apart and sinks back),
// and that the shell offers her beside the demon.
// Run: node tools/cybergirl-check.mjs   (exit 1 on any failure)
import { existsSync, readFileSync } from "node:fs"
import vm from "node:vm"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
const G = {}
vm.runInNewContext(read("modules/sleeper/Cybergirl.js").replace(/^\.pragma library\s*$/m, ""), G)
let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }
const run = (s, secs, stay = false, still = false) => { let moving = true; for (let t = 0; t < secs; t += 1 / 60) moving = G.step(s, 1 / 60, stay, still); return moving }
const W = 1920, H = 1080, K = G.scale(W, H)

let s = G.make(1)
check("undisturbed: nothing moves, nothing is drawn", run(s, 3) === false && s.form === 0 && G.shown(s) === 0, s.form)
G.wake(s); run(s, 3)
check("disturbed: she gathers and starts to smoke", s.form === 1 && s.since > 0 && G.shown(s) === 1, s.form)
run(s, 10)
check("left alone she finishes her cigarette first", s.form === 1 && s.cyc > 9, [s.form, s.cyc])
check("then sinks back, and drawing stops", run(s, 12) === false && s.form === 0 && s.since === 0, s.form)
G.wake(s); run(s, 3); G.touch(s, 100, 100, 100.2, 100, W, H, K, true)
check("a pointer that rests does nothing", s.torn === 0 && s.want === 0, s.torn)
G.touch(s, -9000, 0, 9000, 0, W, H, K, true)
check("nor one that jumps in from elsewhere", s.torn === 0, s.torn)
for (let x = 1000; x < 1400; x += 20) G.touch(s, x, 700, x + 20, 700, W, H, K, true)
const at = (x, y) => (Math.floor(y / H * G.ROWS) * G.COLS + Math.floor(x / W * G.COLS)) * 3
check("the way of the pointer is loosened and pushed along", s.field[at(1200, 700)] > 0.2 && s.field[at(1200, 700) + 1] > 5, s.field.slice(at(1200, 700), at(1200, 700) + 3))
check("and the rest of her is left alone", s.field[at(1200, 300)] < 0.01, s.field[at(1200, 300)])
check("a cell fits a colour", G.cell(s.field, at(1200, 700)).every(v => v >= 0 && v <= 1) && G.cell([0, 0, 0], 0)[1] === 128 / 255 && G.cell([1, -90, 90], 0).every(v => v >= 0 && v <= 1))
for (let i = 0; i < 400; i++) { const a = i * 0.2; G.touch(s, 1200 + 150 * Math.cos(a), 700 + 150 * Math.sin(a), 1200 + 150 * Math.cos(a + 0.2), 700 + 150 * Math.sin(a + 0.2), W, H, K, true); G.step(s, 1 / 60) }
check("keep moving and all of her comes apart", s.gone > 0.6, s.gone)
G.touch(s, -300, -300, 2300, 1500, W, H, K, false)
check("the field stays inside its grid", s.field.length === G.COLS * G.ROWS * 3 && s.field.every(Number.isFinite), s.field.length)
run(s, 12, true)
check("stop and she is whole again, every cell at rest", s.torn === 0 && s.field.every(v => v === 0) && s.gone < 0.001, [s.torn, s.gone])
check("asked to stay, she stays", run(s, 40, true) === true && s.form === 1, s.form)
s = G.make(2)
check("reduced motion: she stands there, without smoke", run(s, 0.1, false, true) === false && s.form === 1 && s.since === 0, s)
check("and sinks back when motion returns", run(s, 25) === false && s.form === 0, s.form)

// ── the meshes ──
const all = G.PARTS.reduce((a, b) => a + b, 0), sum = l => l.reduce((a, m) => a + m.count, 0), whole = G.meshes(1), half = G.meshes(0.5)
check("every grain is drawn once", sum(whole.body) + sum(whole.arm) === all, [sum(whole.body), sum(whole.arm), all])
check("no mesh outgrows its vertices", [...whole.body, ...whole.arm, ...G.covers(1), ...G.smoke(1)].every(m => m.count > 0 && m.count <= 10922))
check("light ink draws half of every part", Math.abs(sum(half.body) + sum(half.arm) - all / 2) < 9 && sum(G.smoke(0.5)) === G.SMOKE / 2, sum(half.arm))
check("she takes 42 % of the screen's height, and fits an upright one", Math.abs(G.scale(1920, 1080) * G.TALL - 1080 * 0.42) < 1e-6 && G.scale(1080, 1920) * 2 * G.AROUND < 1080, G.scale(1080, 1920))
check("the pointer is felt as far as the end of her cigarette", G.AROUND > 994 - 540 + 9 && /reach: .*body\.zone/.test(read("modules/sleeper/CybergirlLayer.qml")))
check("a small screen needs fewer grains", G.share(G.scale(1366, 768), 1) < G.share(G.scale(2560, 1440), 1) && G.share(9, 1) === 1 && G.share(0.1, 0.5) === 0.25)
const arm = G.PARTS[0], hand = G.PARTS.slice(0, 4).reduce((a, b) => a + b, 0)
check("only her sleeve, forearm and hand hide what is behind them", G.covers(1).every(m => m.first >= arm && m.first + m.count <= hand), G.covers(1))

// ── the shell ──
check("the loop is as long in the shader", new RegExp(`LOOP = ${G.LOOP}\\.0`).test(read("components/shaders/cybergirl.glsl")))
check("the demon stays until she is chosen", /who: "demon"/.test(read("services/state/HudState.qml")) && /who === "cybergirl" && girlInstalled/.test(read("services/AshFigure.qml")) && /active: !AshFigure\.girl;.*SleeperLayer[\s\S]*active: AshFigure\.girl;.*CybergirlLayer/.test(read("modules/sleeper/AshHost.qml")))
const card = read("modules/customizer/SleeperCard.qml")
check("Settings offers both", /"sleeper\.who", "demon"/.test(card) && /"sleeper\.who", "cybergirl"/.test(card))
const file = new URL("../modules/sleeper/cybergirl-figure.png", import.meta.url)
if (existsSync(file)) {
    const png = readFileSync(file), px = png.readUInt32BE(16) * png.readUInt32BE(20)
    check("her grains come with the shell: plain 8-bit RGB, three pixels a grain, room for every part", png.readUInt32BE(16) === 1023 && png[24] === 8 && png[25] === 2 && px >= all * 3, px)
}
check("the shell keeps a copy of her in the user's files", /cybergirl-install\.sh/.test(read("services/AshFigure.qml")) && /share"\) \+ "\/chameleon\/cybergirl-figure\.png/.test(read("services/AshFigure.qml")))
console.log(fails ? `${fails} failed` : "cybergirl-check: ok")
process.exit(fails ? 1 : 0)
