// KoiGpu — what the GPU path needs from the worker: each koi's pose as numbers, and its markings as a lookup table.
// Ported from ASCII Koi by pursurer — https://github.com/pursurer/ascii-koi (MIT licence, see LICENSE-ascii-koi beside
// this file). Technique informed by stackedlol/ascii-sharks (MIT). Changes for Chameleon: ES modules run in a WorkerScript,
// a glyph atlas on QML Context2D, Theme colours, no clock/title.
// koi-pond.frag samples every cell against these spines on the GPU (what KoiRaster.mjs does on the CPU for the
// software-renderer fallback), so a frame costs the worker the simulation and ~30 numbers per koi.
//   koi(p)   [32 numbers per koi, deepest first]: spine points 0..7 (x, y), then points 8, 9, L, flare left / right,
//            alpha, the box it and its fins can reach (x0, y0, x1, y1), depth, shadow alpha, colour scheme, LUT row
//   rings(p) [RINGS × 4]: the ring echoes as (x, y, radius, alpha), the strongest first, alpha < 0 = drawn as dots,
//            zero-padded (KoiRaster.ringAt's rings, for koi-pond.frag)
//   lut(p)   the markings as runs [koi, row, col, length, value]*: LUT_W steps of s (0..SKIN_S) by LUT_H steps of v / L
//            (±LUT_V), value 1 = red, 2 = black; everything else is white. Static per koi, sent once per init.
import * as KoiMathNS from "./KoiMath.mjs"
import * as KoiRasterNS from "./KoiRaster.mjs"

// The body runs inside one closure: QML's JS engine reaches a module's own top-level var / function names by a slow
// lookup (measured ~10x a closure local in the worker), so everything is a closure local and only the API is exported.
const koiGpu = (function () {
"use strict"
var DROP_LIFE = KoiMathNS.DROP_LIFE, RING_LIFE = KoiMathNS.RING_LIFE, N = KoiMathNS.N, lerp = KoiMathNS.lerp, skin = KoiMathNS.skin, pose = KoiRasterNS.pose
var LUT_W = 128, LUT_H = 48, LUT_V = 0.14, SKIN_S = 0.74, PER = 32, MOST = 24
var RINGS = 16
var sp = new Float32Array(N * 2), out = [], echoes = [], ringOut = []

function rings(p) {
    echoes.length = 0
    for (var j = 0; j < p.rings.length; j++) {
        var g = p.rings[j], age = p.t - g.born, life = 1 - age / (g.tiny ? 0.7 : g.small ? DROP_LIFE : RING_LIFE)
        if (life <= 0 || age < 0) continue
        for (var q = 0; q < (g.small ? 1 : 2); q++) {
            var ag = age - q * 0.38
            if (ag <= 0) continue
            var a = Math.pow(life, 1.5) * (q ? 0.32 : g.tiny ? 0.28 : g.small ? 0.45 : 0.62)
            echoes.push({ x: g.x, y: g.y, r: (g.small ? ag * 34 + 4 : ag * 74 + 26) * g.k, a: q || g.tiny ? -a : a })
        }
    }
    echoes.sort(function (u, v) { return Math.abs(v.a) - Math.abs(u.a) })
    ringOut.length = RINGS * 4
    for (var i = 0; i < RINGS; i++) {
        var e = i < echoes.length ? echoes[i] : null
        ringOut[i * 4] = e ? e.x : 0; ringOut[i * 4 + 1] = e ? e.y : 0; ringOut[i * 4 + 2] = e ? e.r : 0; ringOut[i * 4 + 3] = e ? e.a : 0
    }
    return ringOut
}

function koi(p) {
    var P = p.P, cw = p.cw, ch = p.ch, diag = Math.hypot(cw, ch)
    var order = p.fish.filter(function (f) { return f.seen > 0 }).sort(function (a, b) { return a.depth - b.depth })
    var n = Math.min(MOST, order.length), j, i
    out.length = n * PER
    for (j = 0; j < n; j++) {
        var f = order[j], fl = pose(p, f, sp), o = j * PER
        for (i = 0; i < N * 2; i++) out[o + i] = Math.round(sp[i] * 16) / 16
        var x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity
        for (i = 0; i < N; i++) { x0 = Math.min(x0, sp[i * 2]); x1 = Math.max(x1, sp[i * 2]); y0 = Math.min(y0, sp[i * 2 + 1]); y1 = Math.max(y1, sp[i * 2 + 1]) }
        var reach = fl.L * 0.3 + diag, depth = lerp(f.depth, 1, f.rise * 0.85)
        out[o + 20] = fl.L; out[o + 21] = fl.left; out[o + 22] = fl.right
        out[o + 23] = (P.dark ? 0.82 : 0.9) * (0.55 + 0.45 * depth) * f.seen
        out[o + 24] = x0 - reach; out[o + 25] = y0 - reach; out[o + 26] = x1 + reach; out[o + 27] = y1 + reach
        out[o + 28] = depth; out[o + 29] = (P.dark ? 0.55 : 0.22) * (0.5 + 0.5 * depth) * f.seen
        out[o + 30] = f.colour % P.koi.length; out[o + 31] = p.fish.indexOf(f)
    }
    return out
}

function lut(p) {
    var runs = []
    for (var k = 0; k < p.fish.length && k < MOST; k++) {
        var f = p.fish[k]
        for (var r = 0; r < LUT_H; r++) {
            var vn = -LUT_V + (r + 0.5) / LUT_H * LUT_V * 2, from = 0, cur = 0
            for (var c = 0; c <= LUT_W; c++) {
                var v = c < LUT_W ? skin(f, (c + 0.5) / LUT_W * SKIN_S, vn, 0) : 0
                if (v === cur) continue
                if (cur) runs.push(k, r, from, c - from, cur)
                cur = v; from = c
            }
        }
    }
    return runs
}

return { koi: koi, rings: rings, lut: lut, RINGS: RINGS, LUT_W: LUT_W, LUT_H: LUT_H, MOST: MOST, PER: PER }
})()
export const koi = koiGpu.koi
export const lut = koiGpu.lut
export const rings = koiGpu.rings
export const RINGS = koiGpu.RINGS
export const LUT_W = koiGpu.LUT_W
export const LUT_H = koiGpu.LUT_H
export const MOST = koiGpu.MOST
export const PER = koiGpu.PER
