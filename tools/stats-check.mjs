#!/usr/bin/env node
// stats-check — services/stats/StatsParse.js (+ the live tools/telemetry-probe.sh output when it runs).
// Run: node tools/stats-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const S = {}
vm.runInNewContext(readFileSync(root + "services/stats/StatsParse.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(S, { HISTORY, parseStat, usage, coreUsage, push, parseProbe, rate, gib, spark })",
    { S, JSON, Math, Number, String, Array })
const j = v => JSON.parse(JSON.stringify(v))
let passed = 0
const check = (name, fn) => { fn(); passed++; console.log("PASS " + name) }

const statA = "cpu  100 0 100 800 0 0 0 0 0 0\ncpu0 50 0 50 400 0 0 0 0 0 0\ncpu1 50 0 50 400 0 0 0 0 0 0\nintr 1 2 3\n"
const statB = "cpu  200 0 200 1000 0 0 0 0 0 0\ncpu0 150 0 100 450 0 0 0 0 0 0\ncpu1 50 0 100 650 0 0 0 0 0 0\n"

check("parseStat-and-usage", () => {
    const a = S.parseStat(statA), b = S.parseStat(statB)
    assert.deepEqual(j(a.all), { total: 1000, idle: 800 })
    assert.equal(a.cores.length, 2)
    assert.equal(S.usage(a.all, b.all), 0.5)
    const cu = S.coreUsage(a.cores, b.cores)
    assert.equal(cu[0], 0.75)
    assert.ok(Math.abs(cu[1] - 1 / 6) < 1e-9)
    assert.equal(S.usage(null, b.all), -1)
    assert.deepEqual(j(S.coreUsage(null, b.cores)), [0, 0])
})

check("push-keeps-a-ring", () => {
    let h = []
    for (let i = 0; i < 70; i++) h = S.push(h, i)
    assert.equal(h.length, S.HISTORY)
    assert.equal(h[0], 10)
    assert.equal(h[59], 69)
    assert.deepEqual(j(S.push([1, 2, 3], 4, 3)), [2, 3, 4])
})

check("parseProbe", () => {
    const p = S.parseProbe('{"gpu":15,"mhz":2400,"disk":{"used":50,"size":200},"top":[{"name":"a","cpu":19.2,"mem":2.5},{"cpu":1}]}')
    assert.deepEqual(j(p), { gpu: 0.15, mhz: 2400, diskUsed: 50, diskSize: 200, top: [{ name: "a", cpu: 19.2, mem: 2.5 }] })
    assert.equal(S.parseProbe("nope"), null)
    assert.equal(S.parseProbe('{"gpu":-1}').gpu, -1)
})

check("rate-and-gib", () => {
    assert.equal(S.rate(500), "500B")
    assert.equal(S.rate(2048), "2K")
    assert.equal(S.rate(3.5 * 1048576), "3.5M")
    assert.equal(S.gib(16101351424), "15.0")
})

check("spark-right-aligned-and-scaled", () => {
    assert.deepEqual(j(S.spark([0.5], 100, 10, 1)), [])
    assert.deepEqual(j(S.spark([0, 1], 59, 10, 1, 1, true)), [{ x: 0, y: 10 }, { x: 59, y: 0 }])
    const pts = S.spark([0, 1], 59, 10, 1)
    assert.deepEqual(j(pts), [{ x: 58, y: 10 }, { x: 59, y: 0 }])
    const auto = S.spark([2, 4], 59, 10, 0, 1)
    assert.equal(auto[0].y, 5)
    const floored = S.spark([0, 0], 59, 10, 0, 1)
    assert.equal(floored[1].y, 10)
})

const B = {}
vm.runInNewContext(readFileSync(root + "services/power/BatteryAlert.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(B, { next })", { B, Number })
check("battery-alert-levels", () => {
    let s = 100
    const step = (pct, dis) => { const r = B.next(pct, dis, s); s = r.sent; return r.fire }
    assert.equal(step(0.5, true), 0)
    assert.equal(step(0.2, true), 20)
    assert.equal(step(0.19, true), 0)          // once per level
    assert.equal(step(0.1, true), 10)
    assert.equal(step(0.05, true), 0)
    assert.equal(step(0.05, false), 0)         // plugged in: re-armed
    assert.equal(s, 100)
    assert.equal(step(8, true), 10)            // 0..100 input, both crossed at once: only 10 %
    assert.equal(step(0.15, true), 0)
    assert.equal(B.next(-1, true, 100).fire, 0)
})

const W = {}
vm.runInNewContext(readFileSync(root + "services/wallpaper/WallTransition.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(W, { ALL, LABELS, normalize, isShader, awwwType, awwwPos, durationSec, resolve, cycle })", { W, Math, Number })
check("wall-transition-options", () => {
    assert.equal(W.normalize("nope"), "wipe")
    assert.equal(W.awwwType("glitch", false), "none")
    assert.equal(W.awwwType("wave", true), "none")
    assert.equal(W.awwwType("wave", false), "wave")
    assert.equal(W.awwwPos("grow"), "cursor")
    assert.equal(W.awwwPos("wipe"), "center")
    assert.equal(W.durationSec(50), "0.20")
    assert.equal(W.durationSec(9000), "4.00")
    assert.ok(W.ALL.every(k => W.LABELS[k]))
    assert.equal(W.resolve("glitch", 0.5), "glitch")
    const picks = new Set([0, 0.2, 0.4, 0.6, 0.8, 0.9999].map(r => W.resolve("random", r)))
    assert.ok(!picks.has("random") && picks.has("fade") && picks.has("glitch"))
    assert.equal(W.cycle("fade", 1), "wipe")
    assert.equal(W.cycle("fade", -1), "glitch")
    assert.equal(W.cycle("glitch", 1), "fade")
    // the state validator's enum must list exactly these
    const v = readFileSync(root + "services/state/StateValidator.js", "utf8").match(/wallTransition: \[([^\]]*)\]/)[1]
    assert.deepEqual(v.split(",").map(s => s.trim().replace(/"/g, "")), [...W.ALL])
})

const live = spawnSync(root + "tools/telemetry-probe.sh", [], { encoding: "utf8", timeout: 10000 })
if (live.status === 0) check("live-probe-parses", () => { const p = S.parseProbe(live.stdout); assert.ok(p && p.diskSize > 0) })
else console.log("SKIP the live disk and GPU probe: tools/telemetry-probe.sh exit " + live.status)

console.log(passed + " checks passed")
