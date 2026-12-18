// KoiEngine — the pond's simulation: koi on spine chains, the cat paw, fish food, rings, drops and the wake.
// Ported from ASCII Koi by pursurer — https://github.com/pursurer/ascii-koi (MIT licence, see LICENSE-ascii-koi beside
// this file). Technique informed by stackedlol/ascii-sharks (MIT). Changes for Chameleon: ES modules run in a WorkerScript,
// a glyph atlas on QML Context2D, Theme colours, no clock/title.
// Fixed steps of STEP from the time given (advance), so the same events give the same pond. No drawing here:
// KoiRaster.mjs turns the koi into cell buffers, KoiScene.mjs encodes a frame, KoiPaint.mjs draws it. Runs in the
// WorkerScript (KoiWorker.mjs); tools/pen-wall-check.mjs imports it in node.
import * as KoiMathNS from "./KoiMath.mjs"
import * as KoiWaterNS from "./KoiWater.mjs"
import * as KoiEventsNS from "./KoiEvents.mjs"

// The body runs inside one closure: QML's JS engine reaches a module's own top-level var / function names by a slow
// lookup (measured ~10x a closure local in the worker), so everything is a closure local and only the API is exported.
const koiEngine = (function () {
"use strict"
var BACK = KoiMathNS.BACK, BEND = KoiMathNS.BEND, CURL = KoiMathNS.CURL, DIP = KoiMathNS.DIP, DROP_LIFE = KoiMathNS.DROP_LIFE, END = KoiMathNS.END, FLICK = KoiMathNS.FLICK, FLOAT = KoiMathNS.FLOAT, HAND = KoiMathNS.HAND, HIGH = KoiMathNS.HIGH, N = KoiMathNS.N, PULL = KoiMathNS.PULL, RING_LIFE = KoiMathNS.RING_LIFE, SEEN = KoiMathNS.SEEN, SHAKE = KoiMathNS.SHAKE, SINK = KoiMathNS.SINK, SINKING = KoiMathNS.SINKING, SQUASH = KoiMathNS.SQUASH, STEP = KoiMathNS.STEP, SWAY = KoiMathNS.SWAY, clamp = KoiMathNS.clamp, h2 = KoiMathNS.h2, lerp = KoiMathNS.lerp, markings = KoiMathNS.markings, seeded = KoiMathNS.seeded, track = KoiMathNS.track, varietyOf = KoiMathNS.varietyOf
var count = KoiWaterNS.count, headX = KoiWaterNS.headX, headY = KoiWaterNS.headY, addWake = KoiWaterNS.addWake, spreadWake = KoiWaterNS.spreadWake
var stepPaws = KoiEventsNS.stepPaws, stepFood = KoiEventsNS.stepFood, mealFor = KoiEventsNS.mealFor, eat = KoiEventsNS.eat
// opts: { most } — the most koi the pond holds (a smaller screen gets fewer, like upstream's room())
function create(opts) {
    var o = opts || {}
    return {
        most: Math.max(1, Math.min(24, Math.round(o.most || 9))),
        vw: 0, vh: 0, cw: 10, ch: 13, cols: 0, rows: 0, K: 1.85, t: 0, acc: 0,
        fish: [], paws: [], rings: [], drops: [], food: [], bubbles: [],
        wake: null, wakeTmp: null, wakeOn: null, wakeList: [], wakeTick: 0, mark: null, markId: 0, tileRGB: null, tileA: null, glyphRGB: null, glyphA: null, glyphCode: null, shade: null,
        touched: [], P: null, lureAt: -10
    }
}

// a new size or cell: fresh buffers; the koi keep their place (as fractions of the pond)
function resize(p, w, h, cw, ch) {
    p.vw = Math.max(1, w); p.vh = Math.max(1, h); p.cw = Math.max(4, cw); p.ch = Math.max(5, ch)
    // koi length follows the screen (upstream) and the cell, so a bigger cell keeps the same look
    p.K = 1.85 * clamp(p.vw / 1000, 0.62, 1) * (p.cw / 10)
    p.cols = Math.ceil(p.vw / p.cw); p.rows = Math.ceil(p.vh / p.ch)
    var n = p.cols * p.rows
    p.tileRGB = new Uint32Array(n); p.tileA = new Float32Array(n); p.glyphRGB = new Uint32Array(n); p.glyphA = new Float32Array(n)
    p.glyphCode = new Uint16Array(n); p.shade = new Float32Array(n); p.wake = new Float32Array(n); p.wakeTmp = new Float32Array(n)
    p.wakeOn = new Uint8Array(n); p.wakeList = []; p.mark = new Uint32Array(n)
    p.touched.length = 0
}

function makeFish(p) {
    p.fish = []
    for (var i = 0; i < p.most; i++) {
        var r = seeded("koi" + i), variety = varietyOf(i)
        var right = i % 2 === 0, a = right ? (r() - 0.5) * 0.3 : Math.PI + (r() - 0.5) * 0.3
        var L0 = 128 + r() * 52, seg = L0 / (N - 1), nodes = new Float32Array(N * 2)
        for (var j = 0; j < N; j++) { nodes[j * 2] = -Math.cos(a) * seg * j; nodes[j * 2 + 1] = -Math.sin(a) * seg * j }
        var seed = i * 97 + 13
        p.fish.push({
            variety: variety, colour: i % 4, seen: 1, seed: seed, marks: markings(variety, seed), a: a, nodes: nodes, seg: seg, L0: L0,
            cruise: 24 + r() * 12, nx: (i * 0.38 + 0.15) % 1, ny: 0.22 + r() * 0.56, depth: 0.35 + r() * 0.65, phase: r() * 6.28,
            beat: 0.5, turn: 0, flee: 0, fleeA: 0, seekX: 0, seekY: 0, seekFrom: 0, seekUntil: 0, seekSoft: false,
            // feeding: how keen, when it may eat again, how close to the surface
            appetite: h2(seed, 5), fullUntil: 0, rise: 0, kick: 0, meal: null
        })
    }
}

// from scratch: the shoal, then three seconds of swimming so it starts in natural curves
function reset(p) {
    makeFish(p)
    p.paws.length = p.rings.length = p.drops.length = p.food.length = p.bubbles.length = 0
    if (p.wake) { p.wake.fill(0); p.wakeTmp.fill(0); p.wakeOn.fill(0); p.wakeList = [] }
    p.wakeTick = 0
    p.t = 0; p.acc = 0; p.lureAt = -10
    var n = count(p)
    for (var i = 0; i < p.fish.length; i++) p.fish[i].seen = i < n ? 1 : 0
    for (var j = 0; j < 90; j++) { p.t += 1 / 30; stepFish(p, 1 / 30) }
}

// real time in, fixed steps out (at most a quarter second's worth); returns the steps taken
function advance(p, dt) {
    p.acc = Math.min(0.25, p.acc + Math.max(0, dt))
    var n = 0
    while (p.acc >= STEP - 1e-9) { p.acc -= STEP; stepAll(p, STEP); n++ }
    return n
}

function stepAll(p, dt) { p.t += dt; stepFish(p, dt); stepPaws(p, dt); stepFood(p, dt) }

// something still moving that wants the full frame rate (a paw, food, rings, drops)
function busy(p) { return p.paws.length + p.food.length + p.rings.length + p.drops.length + p.bubbles.length > 0 }

function angTo(a, b) { return Math.atan2(Math.sin(a - b), Math.cos(a - b)) }

function stepFish(p, dt) {
    var zw = Math.max(1, p.vw), zh = Math.max(1, p.vh), k = p.K, t = p.t, i, j
    var yLo = 0.14, yHi = 1 - yLo, menu = []
    for (i = 0; i < p.food.length; i++) { var q = p.food[i]; if (q.eaten < 0 && t > q.land - 0.25 && t - q.land < FLOAT) { q.claim = 0; menu.push(q) } }
    var n = count(p)
    for (i = 0; i < p.fish.length; i++) {
        var f = p.fish[i]
        // a koi that comes or goes with the pond's size fades over half a second
        var want = i < n ? 1 : 0
        f.seen = clamp(f.seen + Math.sign(want - f.seen) * dt * 2, Math.min(f.seen, want), Math.max(f.seen, want))
        var right = Math.cos(f.a) > 0, base = right ? 0 : Math.PI
        f.beat = 0.5 + 0.5 * Math.sin(t * 0.45 + f.seed)
        var turn = Math.sin(t * 0.29 + f.seed) * 0.32 + Math.sin(t * 0.11 + f.seed * 1.7) * 0.22
        if (f.ny < yLo) turn += right ? 0.7 : -0.7
        if (f.ny > yHi) turn += right ? -0.7 : 0.7
        var tilt = angTo(f.a, base)
        if (Math.abs(tilt) > 1.0) turn -= Math.sign(tilt) * 1.4
        f.turn = lerp(f.turn, turn, Math.min(1, dt * 2))
        var hx = headX(p, f), hy = headY(p, f), hurry = 1, d
        // a paw hit the water: dart away. Food: rise and race to it. Later the curious ones swim back to look.
        f.meal = null
        if (f.flee > 0.02) {
            d = angTo(f.fleeA, f.a)
            f.turn = lerp(f.turn, clamp(d * 5, -4, 4), Math.min(1, dt * 8 * f.flee))
            hurry = 1 + 2.6 * f.flee
            f.flee *= Math.exp(-1.3 * dt)
        } else if (menu.length && (f.meal = mealFor(p, f, menu, hx, hy))) {
            var m = f.meal, dist = Math.hypot(m.x - hx, m.y - hy)
            d = angTo(Math.atan2(m.y - hy, m.x - hx), f.a)
            f.turn = lerp(f.turn, clamp(d * 3.6, -3.4, 3.4), Math.min(1, dt * 7))
            // fast from afar, slower close in so it can turn onto the pellet
            hurry = 1.2 + 1.3 * clamp(dist / (150 * k), 0, 1) * (Math.abs(d) < 1.1 ? 1 : 0.45)
            f.rise = Math.min(1, f.rise + dt * 1.6)
        } else if (t > f.seekFrom && t < f.seekUntil) {
            if (Math.hypot(f.seekX - hx, f.seekY - hy) < (f.seekSoft ? 60 : 26) * k) f.seekUntil = 0
            else {
                d = angTo(Math.atan2(f.seekY - hy, f.seekX - hx), f.a)
                // a soft seek (the pointer) only leans the koi toward it
                f.turn = lerp(f.turn, clamp(d * (f.seekSoft ? 1.2 : 2.6), -2.4, 2.4), Math.min(1, dt * (f.seekSoft ? 1.2 : 3)))
                hurry = f.seekSoft ? 1.1 : 1.4
            }
        }
        if (!f.meal) f.rise = Math.max(0, f.rise - dt * 0.3)
        hurry *= 1 + 0.9 * f.kick
        f.kick *= Math.exp(-3.5 * dt)
        f.a += f.turn * dt
        var speed = f.cruise * (0.65 + 0.7 * f.beat) * hurry
        var dx = Math.cos(f.a) * speed * dt, dy = Math.sin(f.a) * speed * dt
        f.nx += dx * k / zw
        f.ny += dy * k / zh
        // the head stays at the origin, the chain trails it; no joint bends past BEND, so a startled koi curls into a C
        var nd = f.nodes
        for (j = 1; j < N; j++) { nd[j * 2] -= dx; nd[j * 2 + 1] -= dy }
        var bx = -Math.cos(f.a), by = -Math.sin(f.a)
        for (j = 1; j < N; j++) {
            var px = nd[(j - 1) * 2], py = nd[(j - 1) * 2 + 1]
            var vx = nd[j * 2] - px, vy = nd[j * 2 + 1] - py
            var dl = Math.hypot(vx, vy) || 1; vx /= dl; vy /= dl
            var bend = Math.atan2(bx * vy - by * vx, bx * vx + by * vy)
            if (Math.abs(bend) > BEND) {
                var rr = Math.sign(bend) * BEND, c = Math.cos(rr), s = Math.sin(rr)
                vx = bx * c - by * s; vy = bx * s + by * c
            }
            nd[j * 2] = px + vx * f.seg; nd[j * 2 + 1] = py + vy * f.seg
            bx = vx; by = vy
        }
        f.phase += dt * (2.6 + 5 * f.beat) * (1 + 0.6 * f.kick)
        var mg = (f.L0 * k * 1.45) / zw
        if (f.nx > 1 + mg) f.nx = -mg
        if (f.nx < -mg) f.nx = 1 + mg
        // the mouth reaches the pellet: one gulp
        if (f.meal && Math.hypot(f.meal.x - headX(p, f), f.meal.y - headY(p, f)) < 14 * k) eat(p, f.meal, f)
        // wake from the tail
        if (f.seen > 0 && p.wake) {
            var tc = Math.floor((headX(p, f) + nd[(N - 1) * 2] * k) / p.cw), tr = Math.floor((headY(p, f) + nd[(N - 1) * 2 + 1] * k) / p.ch)
            if (tc >= 0 && tr >= 0 && tc < p.cols && tr < p.rows) addWake(p, tr * p.cols + tc, 0.18 * f.beat * dt * 30)
        }
    }
    if (p.wake && (++p.wakeTick % 3) === 0) spreadWake(p, dt * 3)
}

return { create: create, resize: resize, reset: reset, advance: advance, busy: busy }
})()
export const create = koiEngine.create
export const resize = koiEngine.resize
export const reset = koiEngine.reset
export const advance = koiEngine.advance
export const busy = koiEngine.busy
export const count = KoiWaterNS.count
export const poke = KoiEventsNS.poke
export const pawPose = KoiEventsNS.pawPose
export const tipOf = KoiEventsNS.tipOf
export const startle = KoiEventsNS.startle
export const notice = KoiEventsNS.notice
export const feed = KoiEventsNS.feed
