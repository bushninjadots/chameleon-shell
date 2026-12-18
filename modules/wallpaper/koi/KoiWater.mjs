// KoiWater — the pond grid helpers: how many koi it holds, where a head is, and the wake.
// Ported from ASCII Koi by pursurer — https://github.com/pursurer/ascii-koi (MIT licence, see LICENSE-ascii-koi beside
// this file). Technique informed by stackedlol/ascii-sharks (MIT). Changes for Chameleon: ES modules run in a WorkerScript,
// a glyph atlas on QML Context2D, Theme colours, no clock/title.
// Runs in the worker (KoiWorker.mjs); tools/pen-wall-check.mjs imports it in node.
import * as KoiMathNS from "./KoiMath.mjs"

// The body runs inside one closure: QML's JS engine reaches a module's own top-level var / function names by a slow
// lookup (measured ~10x a closure local in the worker), so everything is a closure local and only the API is exported.
const koiWater = (function () {
"use strict"
var BACK = KoiMathNS.BACK, BEND = KoiMathNS.BEND, CURL = KoiMathNS.CURL, DIP = KoiMathNS.DIP, DROP_LIFE = KoiMathNS.DROP_LIFE, END = KoiMathNS.END, FLICK = KoiMathNS.FLICK, FLOAT = KoiMathNS.FLOAT, HAND = KoiMathNS.HAND, HIGH = KoiMathNS.HIGH, N = KoiMathNS.N, PULL = KoiMathNS.PULL, RING_LIFE = KoiMathNS.RING_LIFE, SEEN = KoiMathNS.SEEN, SHAKE = KoiMathNS.SHAKE, SINK = KoiMathNS.SINK, SINKING = KoiMathNS.SINKING, SQUASH = KoiMathNS.SQUASH, STEP = KoiMathNS.STEP, SWAY = KoiMathNS.SWAY, clamp = KoiMathNS.clamp, h2 = KoiMathNS.h2, lerp = KoiMathNS.lerp, markings = KoiMathNS.markings, seeded = KoiMathNS.seeded, track = KoiMathNS.track, varietyOf = KoiMathNS.varietyOf
function count(p) { return Math.round(clamp(Math.max(p.vw / 210, p.vw * p.vh / 85000), Math.min(3, p.most), p.most)) }

function headX(p, f) { return f.nx * p.vw }

function headY(p, f) { return f.ny * p.vh }

function stamp(p, x, y, rad, amt) {
    var c = Math.floor(x / p.cw), r = Math.floor(y / p.ch)
    for (var dr = -rad; dr <= rad; dr++) for (var dc = -rad; dc <= rad; dc++) {
        var cc = c + dc, rr = r + dr, d = Math.hypot(dc, dr * p.ch / p.cw)
        if (cc < 0 || rr < 0 || cc >= p.cols || rr >= p.rows || d > rad) continue
        addWake(p, rr * p.cols + cc, amt * (1 - d / (rad + 1)))
    }
}

// wake: spreads a little and fades (upstream's 0.84 / 0.04 per 60 Hz step, applied every third step as one); only cells
// that hold some wake and their neighbours are visited, and a neighbour beyond the edge counts as the cell itself
function spreadWake(p, dt) {
    var fade = Math.exp(-dt * 1.4), cols = p.cols, rows = p.rows, w = p.wake, o = p.wakeTmp, on = p.wakeOn, j, i
    var keep = Math.max(0.2, 1 - 0.16 * dt * 60), nbK = (1 - keep) / 4
    var list = p.wakeList, cand = []
    for (j = 0; j < list.length; j++) {
        i = list[j]
        if (on[i] !== 2) { on[i] = 2; cand.push(i) }
        var c = i % cols
        if (c > 0 && on[i - 1] !== 2) { on[i - 1] = 2; cand.push(i - 1) }
        if (c < cols - 1 && on[i + 1] !== 2) { on[i + 1] = 2; cand.push(i + 1) }
        if (i >= cols && on[i - cols] !== 2) { on[i - cols] = 2; cand.push(i - cols) }
        if (i + cols < cols * rows && on[i + cols] !== 2) { on[i + cols] = 2; cand.push(i + cols) }
    }
    for (j = 0; j < cand.length; j++) {
        i = cand[j]
        var v = w[i], cc = i % cols
        var nb = (cc > 0 ? w[i - 1] : v) + (cc < cols - 1 ? w[i + 1] : v) + (i >= cols ? w[i - cols] : v) + (i + cols < cols * rows ? w[i + cols] : v)
        var nv = (v * keep + nb * nbK) * fade
        o[i] = nv < 0.012 ? 0 : nv          // well under what is drawn (0.03), so the list stays short
    }
    var next = []
    for (j = 0; j < cand.length; j++) { i = cand[j]; w[i] = o[i]; on[i] = 0; if (w[i] > 0) { on[i] = 1; next.push(i) } }
    p.wakeList = next
}

// adds wake at cell i
function addWake(p, i, amt) {
    p.wake[i] = Math.min(1, p.wake[i] + amt)
    if (!p.wakeOn[i]) { p.wakeOn[i] = 1; p.wakeList.push(i) }
}

// ── the cat's paw ──
function water(p, x, y) { return x >= 0 && x <= p.vw && y >= 0 && y <= p.vh }

return { count: count, headX: headX, headY: headY, stamp: stamp, spreadWake: spreadWake, addWake: addWake, water: water }
})()
export const count = koiWater.count
export const headX = koiWater.headX
export const headY = koiWater.headY
export const stamp = koiWater.stamp
export const spreadWake = koiWater.spreadWake
export const addWake = koiWater.addWake
export const water = koiWater.water
