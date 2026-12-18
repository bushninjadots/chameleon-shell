// KoiEvents — what happens to the pond: the cat paw, fish food, a startling ripple, the pointer.
// Ported from ASCII Koi by pursurer — https://github.com/pursurer/ascii-koi (MIT licence, see LICENSE-ascii-koi beside
// this file). Technique informed by stackedlol/ascii-sharks (MIT). Changes for Chameleon: ES modules run in a WorkerScript,
// a glyph atlas on QML Context2D, Theme colours, no clock/title.
// Left click: a black cat paw reaches in from the nearer edge, dips, tugs the water twice and flicks out with a spray;
// the koi scatter and the two nearest come back to look. Right click: a handful of food; the hungry koi rise and race
// to it. All at the current simulation time, so a run with the same events is the same pond. Runs in the worker.
import * as KoiMathNS from "./KoiMath.mjs"
import * as KoiWaterNS from "./KoiWater.mjs"

// The body runs inside one closure: QML's JS engine reaches a module's own top-level var / function names by a slow
// lookup (measured ~10x a closure local in the worker), so everything is a closure local and only the API is exported.
const koiEvents = (function () {
"use strict"
var BACK = KoiMathNS.BACK, BEND = KoiMathNS.BEND, CURL = KoiMathNS.CURL, DIP = KoiMathNS.DIP, DROP_LIFE = KoiMathNS.DROP_LIFE, END = KoiMathNS.END, FLICK = KoiMathNS.FLICK, FLOAT = KoiMathNS.FLOAT, HAND = KoiMathNS.HAND, HIGH = KoiMathNS.HIGH, N = KoiMathNS.N, PULL = KoiMathNS.PULL, RING_LIFE = KoiMathNS.RING_LIFE, SEEN = KoiMathNS.SEEN, SHAKE = KoiMathNS.SHAKE, SINK = KoiMathNS.SINK, SINKING = KoiMathNS.SINKING, SQUASH = KoiMathNS.SQUASH, STEP = KoiMathNS.STEP, SWAY = KoiMathNS.SWAY, clamp = KoiMathNS.clamp, h2 = KoiMathNS.h2, lerp = KoiMathNS.lerp, markings = KoiMathNS.markings, seeded = KoiMathNS.seeded, track = KoiMathNS.track, varietyOf = KoiMathNS.varietyOf
var count = KoiWaterNS.count, headX = KoiWaterNS.headX, headY = KoiWaterNS.headY, stamp = KoiWaterNS.stamp, water = KoiWaterNS.water
// the nearest pellet this koi can see; pellets other koi already chose count as farther, so the shoal spreads out
function mealFor(p, f, list, hx, hy) {
    if (f.appetite < 0.18 || p.t < f.fullUntil) return null
    var best = null, bd = (240 + 320 * f.appetite) * p.K
    for (var i = 0; i < list.length; i++) {
        var q = list[i], d = Math.hypot(q.x - hx, q.y - hy) + q.claim * 60 * p.K
        if (d < bd) { bd = d; best = q }
    }
    if (best) best.claim++
    return best
}

function eat(p, q, f) {
    q.eaten = p.t
    f.fullUntil = p.t + 0.3 + 0.5 * h2(f.seed, Math.round(p.t * 10))
    f.kick = 1
    p.rings.push({ x: q.x, y: q.y, born: p.t, k: p.K * 0.7, small: true, tiny: false })
    stamp(p, q.x, q.y, 1, 0.6)
    for (var j = 0; j < 3; j++) p.bubbles.push({ x: q.x + (h2(q.seed, j) - 0.5) * 14 * p.K, y: q.y + (h2(q.seed, j + 9) - 0.5) * 10 * p.K, born: p.t + j * 0.09 })
}

// a paw at (x, y): straight in from the nearer edge, top or bottom
function poke(p, x, y) {
    if (p.paws.length >= 3 || !water(p, x, y)) return false
    var k = p.K, fromTop = y <= p.vh - y
    p.paws.push({ x: x, y: y, k: k, ex: x, ey: fromTop ? -46 * k : p.vh + 46 * k, leg: 30, side: h2(Math.round(x), Math.round(y)) < 0.5 ? -1 : 1,
                  born: p.t, hit: false, flung: false, drips: 0 })
    return true
}

// where a paw is in its catch: drawn back, how high, sway, curl, how deep its toes are
function pawState(p, w) {
    var a = p.t - w.born
    var u = (a - SHAKE) / 0.3, shake = u > 0 && u < 1 ? 0.14 * Math.sin(u * 4 * Math.PI) * (1 - u) : 0
    return { back: track(a, BACK), h: track(a, HIGH), swing: (track(a, SWAY) + shake) * w.side, curl: track(a, CURL),
             sink: track(a, SINK), squash: track(a, SQUASH), seen: track(a, SEEN) }
}

// how far the tip reaches in paw units: curled toes fold under
function tipOf(s) { return 5 - 4 * s.curl + HAND * 1.08 }

// the paw on screen: the leg turns about a shoulder beyond the edge; centre, axis u toward the toes, v across, size k
function pawPose(p, w) {
    var s = pawState(p, w), Kp = w.k * 1.9, arm = 120
    var ux = w.x - w.ex, uy = w.y - w.ey, ul = Math.hypot(ux, uy) || 1
    ux /= ul; uy /= ul
    var c = Math.cos(s.swing), n = Math.sin(s.swing), dx = ux * c - uy * n, dy = ux * n + uy * c
    var sx = w.x - ux * arm * Kp, sy = w.y - uy * arm * Kp, r = (arm - s.back) * Kp
    s.ux = dx; s.uy = dy; s.vx = -dy; s.vy = dx; s.cx = sx + dx * r; s.cy = sy + dy * r; s.k = Kp * (1 + 0.5 * s.h)
    return s
}

// scatter the koi near (x, y); the two nearest come back to look from either side (vx, vy: across the paw)
function scatter(p, x, y, reach, strength, vx, vy, curious) {
    var n = count(p), near = []
    for (var i = 0; i < n && i < p.fish.length; i++) { var f = p.fish[i]; near.push({ f: f, d: Math.hypot(headX(p, f) - x, headY(p, f) - y), hx: headX(p, f), hy: headY(p, f) }) }
    near.sort(function (a, b) { return a.d - b.d })
    for (var j = 0; j < near.length; j++) {
        var e = near[j]
        if (e.d < reach) { e.f.flee = Math.max(e.f.flee, strength * (1 - e.d / reach * 0.7)); e.f.fleeA = Math.atan2(e.hy - y, e.hx - x) }
        if (curious && j < 2) {
            var o = (j ? 1 : -1) * 34 * p.K
            e.f.seekX = x - vx * o; e.f.seekY = y - vy * o; e.f.seekFrom = p.t + 1.3 + j * 0.5; e.f.seekUntil = e.f.seekFrom + 3.5; e.f.seekSoft = false
        }
    }
}

function splash(p, w) {
    w.hit = true
    var s = pawPose(p, w), tip = tipOf(s) - 3, x = s.cx + s.ux * tip * s.k, y = s.cy + s.uy * tip * s.k
    p.rings.push({ x: x, y: y, born: p.t, k: w.k, small: false, tiny: false })
    stamp(p, x, y, 4, 0.9)
    scatter(p, x, y, 280 * w.k, 1, s.vx, s.vy, true)
}

// a ripple from (x, y) that startles the koi near it (workspace switch); strength 0..1
function startle(p, x, y, strength) {
    if (!water(p, x, y)) return false
    var k = strength === undefined ? 1 : clamp(strength, 0, 1)
    p.rings.push({ x: x, y: y, born: p.t, k: p.K * (0.6 + 0.6 * k), small: false, tiny: false })
    stamp(p, x, y, 3, 0.7 * k)
    scatter(p, x, y, 300 * p.K * (0.6 + 0.4 * k), 0.75 * k, 0, 0, false)
    return true
}

// the pointer rests at (x, y): every few seconds the nearest idle koi leans over to look
function notice(p, x, y) {
    if (!water(p, x, y) || p.t - p.lureAt < 3) return false
    p.lureAt = p.t
    var best = null, bd = 420 * p.K, n = count(p)
    for (var i = 0; i < n && i < p.fish.length; i++) {
        var f = p.fish[i]
        if (f.flee > 0.02 || f.meal || (p.t > f.seekFrom && p.t < f.seekUntil)) continue
        var d = Math.hypot(headX(p, f) - x, headY(p, f) - y)
        if (d < bd) { bd = d; best = f }
    }
    if (!best) return false
    best.seekX = x; best.seekY = y; best.seekFrom = p.t; best.seekUntil = p.t + 2.5; best.seekSoft = true
    return true
}

function stir(p, w, dt) {
    var s = pawPose(p, w), tip = tipOf(s) + 2
    stamp(p, s.cx + s.ux * tip * s.k, s.cy + s.uy * tip * s.k, 2, 4 * dt)
}

// flicking out, the paw throws a few drops back toward the cat
function fling(p, w) {
    w.flung = true
    var s = pawPose(p, w), seed = Math.round(w.born * 1000)
    for (var j = 0; j < 5; j++) {
        var side = (j - 2) / 2, d = (30 + 36 * h2(j, seed)) * w.k
        var x0 = s.cx + (s.ux * tipOf(s) + s.vx * side * 8) * s.k, y0 = s.cy + (s.uy * tipOf(s) + s.vy * side * 8) * s.k
        p.drops.push({ x0: x0, y0: y0, x1: x0 - s.ux * d + s.vx * side * 18 * w.k, y1: y0 - s.uy * d + s.vy * side * 18 * w.k, born: p.t + j * 0.035, dur: 0.34 + 0.14 * h2(j + 7, seed), k: w.k })
    }
}

// each shake throws a drop off the side of the tip it swings toward
function drip(p, w, dir) {
    var s = pawPose(p, w), a0 = tipOf(s) - 4, s0 = dir * 8, seed = Math.round(w.born * 1000) + w.drips
    var x = s.cx + (s.ux * a0 + s.vx * s0) * s.k, y = s.cy + (s.uy * a0 + s.vy * s0) * s.k, d = (26 + 20 * h2(seed, 3)) * w.k
    p.drops.push({ x0: x, y0: y, x1: x + s.vx * dir * d - s.ux * 8 * w.k, y1: y + s.vy * dir * d - s.uy * 8 * w.k, born: p.t, dur: 0.3, k: w.k })
}

function stepPaws(p, dt) {
    var j
    for (j = 0; j < p.paws.length; j++) {
        var w = p.paws[j], a = p.t - w.born
        if (!w.hit && a >= DIP) splash(p, w)
        if (a > PULL && a < FLICK - 0.02) stir(p, w, dt)
        if (!w.flung && a >= FLICK) fling(p, w)
        if (w.drips < 3 && a >= SHAKE + 0.3 * (0.12 + w.drips * 0.25)) { drip(p, w, (w.drips % 2 ? -1 : 1) * w.side); w.drips++ }
    }
    for (j = p.paws.length - 1; j >= 0; j--) if (p.t - p.paws[j].born >= END) p.paws.splice(j, 1)
    for (j = p.drops.length - 1; j >= 0; j--) {
        var d = p.drops[j]
        if (p.t - d.born < d.dur) continue
        p.rings.push({ x: d.x1, y: d.y1, born: p.t, k: d.k, small: true, tiny: false })
        stamp(p, d.x1, d.y1, 1, 0.5)
        p.drops.splice(j, 1)
    }
    for (j = p.rings.length - 1; j >= 0; j--) { var g = p.rings[j]; if (p.t - g.born >= (g.tiny ? 0.7 : g.small ? DROP_LIFE : RING_LIFE)) p.rings.splice(j, 1) }
}

// ── fish food: a handful tossed at (x, y), n pellets (10 to 14 by default) spraying out and landing around it ──
function feed(p, x, y, count) {
    if (!water(p, x, y)) return false
    var k = p.K, seed = (Math.round(p.t * 1000) * 7919) ^ (Math.round(x) * 31 + Math.round(y) * 17)
    var n = count > 0 ? Math.round(count) : 10 + Math.floor(h2(seed, 1) * 5)
    for (var j = 0; j < n; j++) {
        var a = h2(seed, j * 3 + 2) * Math.PI * 2, d = (12 + 46 * Math.sqrt(h2(seed, j * 3 + 3))) * k
        var tx = clamp(x + Math.cos(a) * d, 6, p.vw - 6), ty = clamp(y + Math.sin(a) * d * 0.8, 6, p.vh - 6)
        var born = p.t + j * 0.012, dur = 0.28 + 0.2 * h2(seed, j * 3 + 4)
        p.food.push({ x0: x, y0: y, x: tx, y: ty, born: born, land: born + dur, seed: seed + j * 131, landed: false, eaten: -1, claim: 0 })
    }
    while (p.food.length > 90) p.food.shift()
    return true
}

function stepFood(p, dt) {
    var j, t = p.t
    for (j = 0; j < p.food.length; j++) {
        var q = p.food[j]
        if (!q.landed && t >= q.land) { q.landed = true; p.rings.push({ x: q.x, y: q.y, born: t, k: p.K * 0.45, small: true, tiny: true }); stamp(p, q.x, q.y, 1, 0.25) }
        // a floating pellet drifts a little on the surface
        if (q.landed && q.eaten < 0) { q.x += Math.sin(t * 0.6 + q.seed) * 2.4 * p.K * dt; q.y += Math.cos(t * 0.45 + q.seed * 1.3) * 1.6 * p.K * dt }
    }
    for (j = p.food.length - 1; j >= 0; j--) {
        var e = p.food[j]
        if ((e.eaten >= 0 && t - e.eaten > 0.05) || (e.landed && t - e.land > FLOAT + SINKING)) p.food.splice(j, 1)
    }
    for (j = p.bubbles.length - 1; j >= 0; j--) if (t - p.bubbles[j].born > 0.75) p.bubbles.splice(j, 1)
}

return { mealFor: mealFor, eat: eat, poke: poke, tipOf: tipOf, pawPose: pawPose, startle: startle, notice: notice, stepPaws: stepPaws, feed: feed, stepFood: stepFood }
})()
export const mealFor = koiEvents.mealFor
export const eat = koiEvents.eat
export const poke = koiEvents.poke
export const tipOf = koiEvents.tipOf
export const pawPose = koiEvents.pawPose
export const startle = koiEvents.startle
export const notice = koiEvents.notice
export const stepPaws = koiEvents.stepPaws
export const feed = koiEvents.feed
export const stepFood = koiEvents.stepFood
