#!/usr/bin/env node
// frame-fx-check — the screen frame's own effects: the sums (services/frame/FrameFx.js), their settings, and that nothing
// ticks or listens while they are off. Run: node tools/frame-fx-check.mjs
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const src = rel => readFileSync(fileURLToPath(new URL("../" + rel, import.meta.url)), "utf8")
const load = (rel, names) => { const out = {}; vm.runInNewContext(src(rel).replace(/^\.(pragma|import).*$/gm, "") + "\n;Object.assign(out, { " + names + " })", { out, Math, Number, Object, Array, JSON }); return out }
const Fx = load("services/frame/FrameFx.js", "pointAt, nearest, reachHeight, windowPoint, spring, dropPlace, newDrop, stepDrop, dropSpot, boltEnds, boltGlow, wave, charge, inks, loopLength, hear")
const Rules = load("services/state/StateRules.js", "frameMusicError")
let n = 0, bad = 0
const ok = (name, pass, got) => { n++; if (!pass) { bad++; console.log("FAIL " + name + (got === undefined ? "" : "  got " + JSON.stringify(got))) } }
const near = (a, b, e = 0.01) => Math.abs(a - b) <= e
const O = [10, 30, 1910, 1070]
let seed = 7
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647

for (const k of [0.05, 0.2, 0.33, 0.45, 0.6, 0.77, 0.93]) {
    const p = Fx.pointAt(O, k), back = Fx.nearest(O, p.x + p.nx * 20, p.y + p.ny * 20)
    ok("a place and its point agree at " + k, near(back.place, k, 0.001) && near(back.off, 20), back)
}
ok("the loop starts top left and runs clockwise", Fx.pointAt(O, 0).x === 10 && Fx.pointAt(O, 0.01).x > 10 && Fx.pointAt(O, 0.01).y === 30)

ok("nothing far away is reached for", Fx.reachHeight(400, 200, 80) === 0)
ok("it rises as the pointer comes near", Fx.reachHeight(60, 200, 80) > Fx.reachHeight(150, 200, 80) && Fx.reachHeight(150, 200, 80) > 0)
ok("and stops short of touching", [20, 40, 70, 120].every(d => Fx.reachHeight(d, 200, 80) < d))
const side = Fx.windowPoint(O, { x: 1500, y: 400, w: 380, h: 300 })
ok("a window is met at its nearest side", side.x === 1880 && side.y === 550, side)
let s = { v: 0, s: 0 }, top = 0
for (let i = 0; i < 120; i++) { s = Fx.spring(s, 60, 1 / 60, 210, 15); top = Math.max(top, s.v) }
ok("the reach overshoots a little, then rests exactly", top > 61 && top < 85 && s.v === 60 && s.s === 0, [top, s])
s = { v: 0, s: 0 }
for (let i = 0; i < 40; i++) s = Fx.spring(s, 60, 0.1, 210, 15)
ok("slow frames do not blow it up", s.v === 60, s)

for (let i = 0; i < 60; i++) {
    const at = Fx.dropPlace(O, rnd()), p = Fx.pointAt(O, at), d0 = Fx.newDrop(O, at, 60, 1, rnd)
    let d = d0, far = 0, t = 0
    while (d && t < 10) { far = Math.max(far, d.off); d = Fx.stepDrop(d, 1 / 60); t += 1 / 60 }
    ok("a drop leaves the frame and comes back", far > 60 + d0.r && far < 420 && t > 0.8 && t < 5, [far, t])
    ok("it starts clear of the corners", Math.min(p.x - 10, 1910 - p.x) < 1 ? Math.min(p.y - 30, 1070 - p.y) > 200 : Math.min(p.x - 10, 1910 - p.x) > 200, p)
    const b = Fx.boltEnds(O, rnd)
    ok("lightning runs from frame to frame", [[b[0], b[1]], [b[2], b[3]]].every(q => near(Fx.nearest(O, q[0], q[1]).off, 0)) && Math.hypot(b[0] - b[2], b[1] - b[3]) > 80, b)
}
ok("a strike ends dark", Fx.boltGlow(0, 0.4, 3) > 0.9 && Fx.boltGlow(0.4, 0.4, 3) === 0)

const w0 = Fx.wave(0), w1 = Fx.wave(0.95), w2 = Fx.wave(1.65)
ok("an alert starts on the far side, meets at its card and sinks", w0.off === 0.5 && w0.power === 0 && w1.off === 0 && w1.power >= 0.9 && w2.power < 0.1 && Fx.wave(1.8) === null, [w0, w1, w2])
let last = 1; for (let t = 0; t < 0.95; t += 0.05) { const o = Fx.wave(t).off; ok("its crests only come closer", o <= last); last = o }

ok("the light is whole above the chosen charge and without a battery", Fx.charge(0.6, 0.3) === 1 && Fx.charge(-1, 0.3) === 1)
ok("and sinks below it", near(Fx.charge(0.15, 0.3), 0.5) && Fx.charge(0, 0.3) === 0)

const paint = list => { const b = []; for (const [c, m] of list) for (let i = 0; i < m; i++) b.push(...c, 255); return b }
const three = Fx.inks(paint([[[20, 60, 200], 500], [[200, 40, 30], 300], [[30, 160, 60], 200], [[12, 12, 12], 24]]))
ok("a cover gives its strongest hues, bright", three.length === 3 && three[0][2] > 0.9 && three[1][0] > 0.9 && three[2][1] > 0.9, three)
ok("a grey cover gives none", Fx.inks(paint([[[90, 90, 92], 900], [[240, 240, 240], 124]])) === null)
ok("one hue still gives three colours in range", Fx.inks(paint([[[200, 90, 20], 1024]])).every(c => c.every(v => v >= 0 && v <= 1)))

// beats: one every half second, every fourth heavier; the same music at a quarter of the loudness
for (const [name, gain] of [["loud", 0.9], ["quiet", 0.25]]) {
    let ear = { was: 0, top: 0, rising: false, hit: 0 }, all = 0, heavy = 0
    for (let i = 0; i < 1250; i++) {
        const t = i * 0.016, k = t % 0.5, on = gain * (Math.floor(t / 0.5) % 4 ? 0.6 : 1) * (k < 0.05 ? k / 0.05 : Math.exp(-(k - 0.05) / 0.12))
        ear = Fx.hear(ear, on, 0.5, 0.016); if (ear.hit > 0.4) all++; if (ear.hit > 0.8) heavy++
    }
    ok("beats are heard in " + name + " music", all >= 38 && all <= 40 && heavy >= 9 && heavy <= 12, [all, heavy])
}
let hum = { was: 0, top: 0, rising: false, hit: 0 }, hums = 0
for (let i = 0; i < 600; i++) { hum = Fx.hear(hum, 0.04 + 0.02 * Math.sin(i / 9), 0.5, 0.016); if (hum.hit) hums++ }
ok("a hum has no beats", hums === 0, hums)

// settings
const KEYS = ["drops", "living", "lightning", "songSpark", "coverColors", "alerts", "batteryDrain"]
const state = src("services/state/GeometryState.qml"), fx = src("components/FrameFx.qml"), ui = src("services/Ui.qml"), section = src("modules/customizer/FrameFxSection.qml")
for (const k of KEYS) {
    ok(k + " is a switch, off until chosen", Rules.frameMusicError("frameMusic." + k, k, true) === "" && Rules.frameMusicError("frameMusic." + k, k, 1) !== "" && new RegExp("\\b" + k + ": false").test(state))
    ok(k + " has its row in Settings and does something", section.includes('key: "' + k + '"') && fx.includes("cfg." + k + " === true") && ui.match(/frameLives:.*/)[0].includes('"' + k + '"'))
}
for (const k of ["dropsAmount", "dropsSize", "livingStrength", "lightningStrength", "songSparkStrength", "alertsStrength", "batteryFrom"])
    ok(k + " is 0..1, shown in Settings and used", Rules.frameMusicError("frameMusic." + k, k, 0.4) === "" && Rules.frameMusicError("frameMusic." + k, k, 1.4) !== "" && section.includes('key: "' + k + '"') && fx.includes('amount("' + k + '"') && state.includes(k + ": "))
ok("no effect without a frame", /frameLives: frameMoves \|\| ShellState\.bezelWidth > 0 &&/.test(ui))
ok("the pointer is only asked for while something reaches", /asking: path !== "" && \(covered \? edgers > 0 : users \+ watchers \+ lights > 0\)/.test(src("services/FrameSense.qml")) && /_users: living \? 1 : 0/.test(fx) && /Component\.onDestruction: FrameSense\.users -= _held/.test(fx))
ok("reduced motion stops all that moves", /moves: awake && !Theme\.reducedMotion/.test(fx) && ["drops", "living", "lightning", "alerts"].every(k => fx.includes("bool " + k + ": moves && ")))
ok("the sound is only heard for the swell, drops or lightning", /wantAudio: on && \(Ui\.frameMoves \|\| swell\.fx\.hears\)/.test(src("modules/FrameMusicLayer.qml")))

ok("the line lies in one window, whichever is on top", /contour\.cut\(swelling \? paint\.lineDepth : 0\)/.test(src("modules/ScreenBezelLayer.qml")) && /frame: paint/.test(src("modules/FrameMusicLayer.qml")) && /lineDepth: root\.frame\.lineDepth/.test(src("components/FrameMusicTuned.qml")) && /root \+ 0\.5 \+ u\.cover\.w/.test(src("components/shaders/frame-music-swell.frag")))

if (bad) { console.log(`FAIL frame-fx-check: ${bad} of ${n} cases`); process.exit(1) }
console.log(`PASS frame-fx-check: ${n} cases`)
