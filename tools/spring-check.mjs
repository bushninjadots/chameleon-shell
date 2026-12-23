#!/usr/bin/env node
// spring-check — components/Spring.js (exact damped springs + reveal travel) and its QML driver SpringTravel.qml.
// Run: node tools/spring-check.mjs  (exit 1 on failure)
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const S = vm.runInNewContext(readFileSync(root + "components/Spring.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;({ step, preset, travel, frameStep })", { Math, Number })
let fails = 0, pass = 0
const ok = (n, c, got) => { if (c) pass++; else { fails++; console.log("FAIL " + n + (got === undefined ? "" : "  got: " + JSON.stringify(got))) } }

// run a travel at a fixed frame rate until done or tMax; returns { p, v, t, peak, done }
function run(p, v, to, hz, style, speed, tMax) {
    let t = 0, peak = p, done = false
    const dt = 1 / hz
    while (t < tMax - 1e-9 && !done) {
        const r = S.travel(p, v, to, dt, style, speed)
        p = r.p; v = r.v; done = r.done; t += dt; peak = Math.max(peak, p)
    }
    return { p, v, t, peak, done }
}

// exact step: frame rate does not change the motion
const a = (() => { let s = { x: 0, v: 0 }; for (let i = 0; i < 18; i++) s = S.step(s.x, s.v, 1, 576, 36, 1 / 60); return s })()
const c = S.step(0, 0, 1, 576, 36, 0.3)
ok("60 Hz and one 0.3 s step agree", Math.abs(a.x - c.x) < 1e-9 && Math.abs(a.v - c.v) < 1e-9, [a, c])
const d = (() => { let s = { x: 0, v: 0 }; for (let i = 0; i < 30; i++) s = S.step(s.x, s.v, 1, 467, 2 * Math.sqrt(467), 0.01); return s })()
const e = S.step(0, 0, 1, 467, 2 * Math.sqrt(467), 0.3)
ok("critically damped steps compose exactly", Math.abs(d.x - e.x) < 1e-9, [d, e])
const o = S.step(0, 0, 1, 100, 40, 0.2)
ok("overdamped moves towards target without passing it", o.x > 0 && o.x < 1, o)

// presets
const slide = run(0, 0, 1, 144, "slide", 1, 2)
ok("slide never overshoots", slide.peak <= 1 + 1e-9, slide.peak)
ok("slide opens and lands exactly on 1", slide.done && slide.p === 1 && slide.v === 0, slide)
const nine = (() => { let p = 0, v = 0, t = 0; while (p < 0.9) { const r = S.travel(p, v, 1, 1 / 240, "slide", 1); p = r.p; v = r.v; t += 1 / 240 } return t })()
ok("slide is 90 % open within 200 ms", nine <= 0.2, nine)
const pop = run(0, 0, 1, 144, "pop", 1, 2)
ok("pop overshoots a little (1-5 %)", pop.peak > 1.01 && pop.peak < 1.05, pop.peak)
ok("unknown style moves like slide", run(0, 0, 1, 144, "nope", 1, 2).peak <= 1 + 1e-9)
const close = run(1, 0, 0, 144, "slide", 1, 1)
ok("close lands on 0 within 200 ms", close.done && close.p === 0 && close.t <= 0.2, close)
ok("pop closes without bouncing back out", run(1, 0, 0, 144, "pop", 1, 1).p === 0)

// reversal keeps its velocity
const half = run(1, 0, 0, 144, "slide", 1, 0.06)
const back = S.travel(half.p, half.v, 1, 1 / 144, "slide", 1)
ok("reversing mid-close carries on inward for a moment (no jump)", half.v < 0 && back.p < half.p && Math.abs(back.p - half.p) < 0.05, [half, back])
const back2 = run(half.p, half.v, 1, 144, "slide", 1, 2)
ok("…then reopens and lands on 1", back2.done && back2.p === 1)

// speed scales time; speed 0 lands at once
const slow = run(0, 0, 1, 144, "slide", 2, 4), fast = run(0, 0, 1, 144, "slide", 1, 4)
ok("speed 2 takes about twice as long", Math.abs(slow.t / fast.t - 2) < 0.05, [slow.t, fast.t])
const inst = S.travel(0.3, 2, 1, 1 / 60, "slide", 0)
ok("speed 0 lands at once", inst.done && inst.p === 1 && inst.v === 0, inst)
ok("bad input is safe", !isNaN(S.travel(NaN, undefined, 1, 1 / 60, "slide", 1).p))

// a slow first frame (the panel being drawn for the first time) must not jump the opening forward
ok("frameStep: the first frames count as 1/60 s at most", [0, 1, 2, 3].every(t => S.frameStep(0.2, t) === 1 / 60))
ok("frameStep: later stalls count as 1/30 s at most", S.frameStep(0.2, 4) === 1 / 30)
ok("frameStep: a normal frame is kept as it is", S.frameStep(1 / 120, 0) === 1 / 120 && S.frameStep(-1, 9) === 0)

// driver
const q = readFileSync(root + "components/SpringTravel.qml", "utf8")
ok("driver steps on a FrameAnimation only while running", /FrameAnimation\s*\{[^}]*running:\s*root\.running/.test(q), null)
ok("driver lands at once under reduced motion", /Theme\.reducedMotion/.test(q) && /function go\(/.test(q))

console.log(fails ? fails + " failed, " + pass + " passed" : "PASS " + pass + " spring checks")
process.exit(fails ? 1 : 0)
