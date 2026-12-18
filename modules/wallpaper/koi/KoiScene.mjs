// KoiScene — one frame of the pond as flat number lists, for the main thread to replay (worker side).
// Ported from ASCII Koi by pursurer — https://github.com/pursurer/ascii-koi (MIT licence, see LICENSE-ascii-koi beside
// this file). Technique informed by stackedlol/ascii-sharks (MIT). Changes for Chameleon: ES modules run in a WorkerScript,
// a glyph atlas on QML Context2D, Theme colours, no clock/title.
// Everything is bucketed here so KoiPaint.life() only sets a style once per bucket:
//   shade  [aQ, n, cell × n]*            tiles [colour, aQ, n, cell × n]*       glyphs [aQ, n, (cell, row, col) × n]*
//   water  [aQ, n, (cell, col) × n]*     (the caustic net and sparks, refreshed a few rows per tick)
// aQ is the alpha in 24ths; row is the glyph colour's atlas row (P.rowOf), col its glyph (KoiPaint.GLYPHS).
import * as KoiMathNS from "./KoiMath.mjs"
import * as KoiRasterNS from "./KoiRaster.mjs"
import * as KoiPaintNS from "./KoiPaint.mjs"

// The body runs inside one closure: QML's JS engine reaches a module's own top-level var / function names by a slow
// lookup (measured ~10x a closure local in the worker), so everything is a closure local and only the API is exported.
const koiScene = (function () {
"use strict"
var DOT = KoiMathNS.DOT, caus = KoiMathNS.caus, h2 = KoiMathNS.h2, pack = KoiMathNS.pack, ringAt = KoiRasterNS.ringAt, glyphCol = KoiPaintNS.glyphCol
const DOTC = DOT.charCodeAt(0)

function aq(a) { return Math.round((a > 1 ? 1 : a) * 24) }

// dense buckets: one array per key (alpha step, or tile id × 25 + alpha step), reused frame to frame
function Buckets() { this.lists = []; this.used = [] }
Buckets.prototype.at = function (key) {
    let l = this.lists[key]
    if (l === undefined) l = this.lists[key] = []
    if (l.length === 0) this.used.push(key)
    return l
}
// flattens to [head(key)..., n, items...]* (n = items / per) and empties the buckets for the next frame
Buckets.prototype.flat = function (per, head) {
    const out = []
    for (let k = 0; k < this.used.length; k++) {
        const key = this.used[k], it = this.lists[key]
        head(out, key)
        out.push(it.length / per)
        for (let j = 0; j < it.length; j++) out.push(it[j])
        it.length = 0
    }
    this.used.length = 0
    return out
}
const S = new Buckets(), T = new Buckets(), G = new Buckets(), W = new Buckets(), O = new Buckets()
const headQ = (out, key) => { out.push(key) }

let ringMask = null
// the frame after KoiRaster.frame(p): shadows, tiles, and every glyph (rings and wake on open water, then the koi's).
// gpu (koi-pond.frag draws the koi and the rings): glyphs are [key, n, cell × n]* with key = (over × 16 + col) × 25 + aQ, all ink;
// over = a drop in the air, drawn over a koi (KoiGpuView paints them into its overlay texture).
function encode(p, gpu) {
    const P = p.P, cols = p.cols, rows = p.rows, cw = p.cw, ch = p.ch
    let i, j, q, l
    const sl = p.shadeList || []
    for (j = 0; j < sl.length; j++) { i = sl[j]; if ((q = aq(p.shade[i])) > 0) S.at(q).push(i) }
    const touched = p.touched, tileOf = P.tileOf
    for (j = 0; j < touched.length; j++) {
        i = touched[j]
        if (p.tileA[i] > 0 && (q = aq(p.tileA[i])) > 0) { const id = tileOf[p.tileRGB[i]]; if (id !== undefined) T.at(id * 25 + q).push(i) }
    }
    const ink = P.rowOf[pack(P.ink)]
    // rings: only the cells inside a ring's box (gpu: koi-pond.frag draws them from KoiGpu.rings)
    if (p.rings.length && !gpu) {
        if (!ringMask || ringMask.length !== cols * rows) ringMask = new Uint8Array(cols * rows)
        const marked = []
        // only the cells on each circle's band (two short runs per row), not the whole box
        const band = cw * 0.62 + cw
        for (const g of p.rings) {
            const age = p.t - g.born
            for (let k = 0; k < (g.small ? 1 : 2); k++) {
                const ag = age - k * 0.38
                if (ag <= 0) continue
                const R = (g.small ? ag * 34 + 4 : ag * 74 + 26) * g.k, ro = R + band, ri = Math.max(0, R - band)
                const rA = Math.max(0, Math.floor((g.y - ro) / ch)), rB = Math.min(rows - 1, Math.floor((g.y + ro) / ch))
                for (let rr = rA; rr <= rB; rr++) {
                    const dy = Math.max(0, Math.abs(rr * ch + ch / 2 - g.y) - ch / 2)
                    if (dy > ro) continue
                    const xo = Math.sqrt(ro * ro - dy * dy), xi = dy < ri ? Math.sqrt(ri * ri - dy * dy) : 0
                    for (let s = -1; s <= 1; s += 2) {
                        const xa = g.x + s * xi, xb = g.x + s * xo
                        const cA = Math.max(0, Math.floor(Math.min(xa, xb) / cw)), cB = Math.min(cols - 1, Math.floor(Math.max(xa, xb) / cw))
                        for (let cc = cA; cc <= cB; cc++) { const m = rr * cols + cc; if (!ringMask[m]) { ringMask[m] = 1; marked.push(m) } }
                    }
                }
            }
        }
        for (const m of marked) {
            ringMask[m] = 0
            if (p.tileA[m] > 0 || p.glyphA[m] > 0) continue
            const hit = ringAt(p, (m % cols) * cw + cw / 2, ((m / cols) | 0) * ch + ch / 2)
            if (hit && (q = aq(hit.a)) > 0) { const col = glyphCol(hit.g.charCodeAt(0)); if (col >= 0) { if (gpu) O.at(col * 25 + q).push(m); else G.at(q).push(m, ink, col) } }
        }
    }
    // the wake behind each koi
    const wl = p.wakeList, colon = glyphCol(58), dotCol = glyphCol(DOTC)
    for (j = 0; j < wl.length; j++) {
        i = wl[j]
        const v = p.wake[i]
        if (v <= 0.03 || p.tileA[i] > 0 || p.glyphA[i] > 0) continue
        if ((q = aq(Math.min(0.5, v * 1.2))) > 0) { if (gpu) O.at((v > 0.25 ? colon : dotCol) * 25 + q).push(i); else G.at(q).push(i, ink, v > 0.25 ? colon : dotCol) }
    }
    // the koi's own glyphs, and drops in flight
    const rowOf = P.rowOf
    for (j = 0; j < touched.length; j++) {
        i = touched[j]
        if (!(p.glyphA[i] > 0) || p.glyphCode[i] === 32 || (q = aq(p.glyphA[i])) <= 0) continue
        const col = glyphCol(p.glyphCode[i]), row = rowOf[p.glyphRGB[i]]
        if (col < 0) continue
        if (gpu) O.at((16 + col) * 25 + q).push(i); else G.at(q).push(i, row === undefined ? ink : row, col)
    }
    return { t: p.t, shade: S.flat(1, headQ), tiles: T.flat(1, (out, key) => { out.push(P.tileList[(key / 25) | 0], key % 25) }), glyphs: gpu ? O.flat(1, headQ) : G.flat(3, headQ),
             food: p.food.map(f => ({ x0: f.x0, y0: f.y0, x: f.x, y: f.y, born: f.born, land: f.land, landed: f.landed, eaten: f.eaten })),
             bubbles: p.bubbles.map(b => ({ x: b.x, y: b.y, born: b.born })),
             paws: p.paws.map(w => ({ x: w.x, y: w.y, k: w.k, ex: w.ex, ey: w.ey, leg: w.leg, side: w.side, born: w.born })) }
}

// The caustic net on open water, worked out `rowsPer` rows at a time (0 = all at once); returns the water list once a
// pass is done, else null. p.causBuf keeps the light per cell, which the koi's glints read too.
function waterStep(p, rowsPer) {
    const cols = p.cols, rows = p.rows, cw = p.cw, ch = p.ch
    if (!p.causBuf || p.causBuf.length !== cols * rows) { p.causBuf = new Float32Array(cols * rows); p.waterRow = 0 }
    if (!p.waterRow) p.waterT = p.t
    // the net is ~4 cells across, so caus() runs on every other cell of every other row and the rest is interpolated
    // (rows in pairs: an even row is sampled, the odd row below is the mean of its neighbours once both are in)
    const cb = p.causBuf, t = p.waterT
    let end = rowsPer > 0 ? Math.min(rows, p.waterRow + rowsPer) : rows
    if (end < rows && end % 2) end++
    for (let r = p.waterRow; r < end; r++) {
        if (r % 2) continue
        const o = r * cols, y = r * ch + ch / 2
        for (let c = 0; c < cols; c += 2) cb[o + c] = caus(c * cw + cw / 2, y, t)
        for (let c = 1; c < cols; c += 2) cb[o + c] = c + 1 < cols ? (cb[o + c - 1] + cb[o + c + 1]) * 0.5 : cb[o + c - 1]
        if (r >= 2) for (let c = 0; c < cols; c++) cb[o - cols + c] = (cb[o - 2 * cols + c] + cb[o + c]) * 0.5
    }
    if (end >= rows && rows % 2 === 0) for (let c = 0; c < cols; c++) cb[(rows - 1) * cols + c] = cb[(rows - 2) * cols + c]
    p.waterRow = end >= rows ? 0 : end
    if (p.waterRow) return null
    const dash = glyphCol(45), tilde = glyphCol(126), dot = glyphCol(DOTC)
    for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) {
        const i = r * cols + c, cl = cb[i]
        let a = 0, col = dot
        if (cl > 0.8) { a = (cl - 0.8) * 1.3; col = cl > 0.94 ? tilde : cl > 0.87 ? dash : dot }
        else { const h = h2(c, r); if (h < 0.022) a = 0.1 + 0.12 * (0.5 + 0.5 * Math.sin(t * 0.9 + h * 900)) }
        const q = aq(a)
        if (q > 0) W.at(q).push(i, col)
    }
    return W.flat(2, headQ)
}

return { encode: encode, waterStep: waterStep }
})()
export const encode = koiScene.encode
export const waterStep = koiScene.waterStep
