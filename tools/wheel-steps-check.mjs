#!/usr/bin/env node
// wheel-steps-check — components/WheelSteps.js (chameleon-j8t). Run: node tools/wheel-steps-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const src = readFileSync(new URL("../components/WheelSteps.js", import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, "")
const W = {}
vm.runInNewContext(src + "\n;W.feed = feed; W.accel = accel", { W })
let n = 0
const ok = (c, m) => { assert.ok(c, m); n++ }
function run(events, opts) {           // events: [angleY, pixelY, t]
    let acc = {}, total = 0, count = 0
    for (const [ay, py, t] of events) { const r = W.feed(acc, ay, py, t, opts); acc = r.acc; total += r.steps; if (r.steps) count++ }
    return { total, count }
}
// classic mouse: one notch = one step, direction kept
ok(run([[120, 0, 0]]).total === 1, "notch up = +1")
ok(run([[-120, 0, 0]]).total === -1, "notch down = -1")
ok(run([[-120, 0, 0], [-120, 0, 50], [-120, 0, 100]]).total === -3, "three notches = three steps")
// high-resolution wheel: 8 x 15 = one notch
ok(run(Array.from({ length: 8 }, (_, i) => [15, 0, i * 10])).total === 1, "hi-res accumulates to one step")
// horizontal-only events do nothing (was: "down")
ok(run([[0, 0, 0], [0, 0, 10]]).total === 0, "y = 0 is not a step")
// touchpad swipe: 40 events of 6 px = 240 px -> 6 steps at 40 px, 3 at 80 px (was 40 steps)
const swipe = Array.from({ length: 40 }, (_, i) => [-12, -6, i * 8])
ok(run(swipe).total === -6, "touchpad 240 px = 6 steps at 40 px")
ok(run(swipe, { pxPerStep: 80 }).total === -3, "touchpad 240 px = 3 steps at 80 px")
// cooldown: a long swipe on a discrete action gives one step per cooldown
ok(run(swipe, { cooldownMs: 400 }).count === 1, "cooldown: one skip per 320 ms swipe")
ok(run(Array.from({ length: 100 }, (_, i) => [-12, -6, i * 10]), { cooldownMs: 400 }).count === 3, "cooldown: 1 s swipe -> 3 skips")
// idle gap resets a partial accumulation; a direction flip resets it too
ok(run([[60, 0, 0], [60, 0, 1000]]).total === 0, "two half notches 1 s apart are not a step")
ok(run([[100, 0, 0], [-100, 0, 10], [-40, 0, 20]]).total === -1, "flip restarts the sum")
// source switch (mouse after touchpad) restarts
ok(run([[0, -30, 0], [-120, 0, 10]]).total === -1, "angle after px starts fresh")
// accel: slow notches stay one card each; a fast spin ramps to 2 then 3 cards per notch; a pause or flip resets
function spin(times, gap, dir = -1) {
    let st = {}, out = []
    for (let i = 0; i < times; i++) { const r = W.accel(st, dir, i * gap); st = r.state; out.push(r.steps) }
    return out
}
ok(spin(10, 200).every(s => s === -1), "slow notches: one card each")
ok(JSON.stringify(spin(12, 30)) === JSON.stringify([-1, -1, -1, -1, -2, -2, -2, -2, -3, -3, -3, -3]), "fast spin ramps 1 -> 2 -> 3")
ok(spin(30, 30).every(s => Math.abs(s) <= 3), "speed-up caps at 3 cards")
ok((() => { let st = {}; for (let i = 0; i < 8; i++) st = W.accel(st, -1, i * 30).state; return W.accel(st, -1, 8 * 30 + 500).steps === -1 })(), "a pause resets the speed-up")
ok((() => { let st = {}; for (let i = 0; i < 8; i++) st = W.accel(st, -1, i * 30).state; return W.accel(st, 1, 8 * 30 + 10).steps === 1 })(), "a direction flip resets the speed-up")
ok(W.accel({}, 0, 0).steps === 0, "no step, no move")
console.log("wheel-steps-check: " + n + " checks passed")
