// KoiRaster — each koi into the pond's cell buffers.
// Ported from ASCII Koi by pursurer — https://github.com/pursurer/ascii-koi (MIT licence, see LICENSE-ascii-koi beside
// this file). Technique informed by stackedlol/ascii-sharks (MIT). Changes for Chameleon: ES modules run in a WorkerScript,
// a glyph atlas on QML Context2D, Theme colours, no clock/title.
// Every character cell near a koi is sampled against the nearest point on its spine (coverage from the distance to
// the edge, for soft edges), classified as body, fin, eye or barbel, coloured by the koi's markings and shaded by a
// light from the upper left: lit skin gets sparse glyphs, shadowed skin dense ones. A koi also casts a shadow on the pond
// floor. Reads the colours from p.P (KoiPaint.palette). Runs in the worker.
import * as KoiMathNS from "./KoiMath.mjs"

// The body runs inside one closure: QML's JS engine reaches a module's own top-level var / function names by a slow
// lookup (measured ~10x a closure local in the worker), so everything is a closure local and only the API is exported.
const koiRaster = (function () {
"use strict"
var BODY_END = KoiMathNS.BODY_END, DOT = KoiMathNS.DOT, DROP_LIFE = KoiMathNS.DROP_LIFE, N = KoiMathNS.N, RING_LIFE = KoiMathNS.RING_LIFE, caus = KoiMathNS.caus, clamp = KoiMathNS.clamp, classify = KoiMathNS.classify, halfW = KoiMathNS.halfW, hit = KoiMathNS.hit, lerp = KoiMathNS.lerp, lineGlyph = KoiMathNS.lineGlyph, pack = KoiMathNS.pack, skin = KoiMathNS.skin
// the RAMP's char codes (sparse to dense)
var RAMPC = [32, 46, 58, 45, 61, 43, 42, 35, 37, 64]
// how far each spine segment's part of the koi reaches, in koi lengths: head, pectoral fins, body, pelvic fins, tail
// (measured by sweeping classify() over each segment's stretch with the fins flared their widest)
var REACH = [0.13, 0.24, 0.3, 0.15, 0.15, 0.08, 0.08, 0.21, 0.29]
var cells = []
// the same in 36 steps along the koi (each the widest of itself and its neighbours, plus a little)
var EXT = [0.105, 0.120, 0.123, 0.124, 0.128, 0.176, 0.239, 0.276, 0.295, 0.296, 0.296, 0.296, 0.142, 0.141, 0.137, 0.132, 0.144, 0.149,
           0.149, 0.149, 0.142, 0.080, 0.070, 0.061, 0.053, 0.058, 0.082, 0.112, 0.145, 0.179, 0.211, 0.240, 0.263, 0.279, 0.284, 0.284]

var spine = new Float32Array(N * 2), arc = new Float32Array(N)
// the last sample(): arc position, signed distance, distance, segment tangent and index
var S = 0, V = 0, D = 0, TX = 1, TY = 0, SEG = 0, arcTotal = 1

function sample(px, py, L, flareL, flareR, from, to) {
    var best = Infinity, bs = 0, sign = 1, past = 0, ahead = 0, lateral = 0
    for (var n = from; n <= to; n++) {
        var ax = spine[n * 2], ay = spine[n * 2 + 1], sx = spine[n * 2 + 2] - ax, sy = spine[n * 2 + 3] - ay
        var len2 = sx * sx + sy * sy || 1, raw = ((px - ax) * sx + (py - ay) * sy) / len2, u = raw < 0 ? 0 : raw > 1 ? 1 : raw
        var ex = px - ax - sx * u, ey = py - ay - sy * u, d2 = ex * ex + ey * ey
        if (d2 < best) {
            var len = Math.sqrt(len2), cross = sx * (py - ay) - sy * (px - ax)
            best = d2; bs = (arc[n] + u * len) / arcTotal; sign = cross >= 0 ? 1 : -1
            past = n === N - 2 ? Math.max(0, raw - 1) * len : 0
            ahead = n === 0 ? Math.max(0, -raw) * len : 0
            lateral = Math.abs(cross) / len; TX = sx / len; TY = sy / len; SEG = n
        }
    }
    D = Math.sqrt(best); S = bs; V = D * sign
    return classify(bs, D / L, past / L, sign > 0 ? flareL : flareR, ahead / L, lateral / L)
}

// clears what the last frame wrote
function clear(p) {
    for (var j = 0; j < p.touched.length; j++) { var i = p.touched[j]; p.tileA[i] = 0; p.glyphA[i] = 0 }
    p.touched.length = 0
    const sl = p.shadeList || (p.shadeList = [])
    for (let j = 0; j < sl.length; j++) p.shade[sl[j]] = 0
    sl.length = 0
}

// All koi (deepest first, so the shallow ones lie on top) and the drops in flight. A koi moves well under a cell a
// frame, so each one is re-sampled every `stride` frames in turn (1 = every frame) and its cells kept in between.
// noKoi (the GPU path, koi-pond.frag draws the koi): only clears and adds the drops.
function frame(p, stride, noKoi) {
    clear(p)
    if (noKoi) { drops(p); return }
    var st = Math.max(1, stride || 1), tick = p.rasterTick = (p.rasterTick || 0) + 1
    var order = p.fish.filter(function (f) { return f.seen > 0 }).sort(function (a, b) { return a.depth - b.depth })
    for (var j = 0; j < order.length; j++) {
        var f = order[j]
        if (!f.cache || f.cacheCw !== p.cw || f.cacheVw !== p.vw || f.cacheP !== p.P || (tick + p.fish.indexOf(f)) % st === 0) rasterize(p, f)
        compose(p, f.cache)
    }
    drops(p)
}
// writes one koi's kept cells into the pond's buffers
function compose(p, k) {
    var j, i, c = k.cells
    for (j = 0; j < c.length; j += 6) {
        i = c[j]
        if (!p.tileA[i] && !p.glyphA[i]) p.touched.push(i)
        if (c[j + 2] > 0) { p.tileRGB[i] = c[j + 1]; p.tileA[i] = c[j + 2] }
        if (c[j + 4] > 0) { p.glyphRGB[i] = c[j + 3]; p.glyphA[i] = c[j + 4]; p.glyphCode[i] = c[j + 5] }
    }
    var s = k.shade
    const sl = p.shadeList
    for (j = 0; j < s.length; j += 2) {
        const si = s[j]
        if (p.shade[si] === 0) sl.push(si)
        if (p.shade[si] < s[j + 1]) p.shade[si] = s[j + 1]
    }
}

// one koi's pose this frame: its spine (with the swimming wiggle) into sp, and how far its fins flare on each side.
// Shared with the GPU path (KoiGpu.mjs), which sends the same spine to koi-pond.frag.
var flare = { L: 0, left: 1, right: 1 }
function pose(p, f, sp) {
    var k = p.K, hx = f.nx * p.vw, hy = f.ny * p.vh, L = f.L0 * k
    var swim = 0.25 + 0.9 * f.beat, n
    for (n = 0; n < N; n++) {
        var s0 = n / (N - 1), a = Math.max(0, n - 1), b = Math.min(N - 1, n + 1)
        var tx0 = f.nodes[a * 2] - f.nodes[b * 2], ty0 = f.nodes[a * 2 + 1] - f.nodes[b * 2 + 1], tl = Math.hypot(tx0, ty0) || 1
        tx0 /= tl; ty0 /= tl
        var off = L * 0.045 * (0.05 + 0.95 * Math.pow(s0, 2.2)) * swim * Math.sin(f.phase - s0 * 4.6)
        sp[n * 2] = hx + f.nodes[n * 2] * k - ty0 * off
        sp[n * 2 + 1] = hy + f.nodes[n * 2 + 1] * k + tx0 * off
    }
    var bank = clamp(f.turn * 0.5, -0.3, 0.3), scull = 0.15 * (1 - f.beat) * Math.sin(f.phase * 0.5)
    flare.L = L; flare.left = 1 + scull - bank; flare.right = 1 - scull + bank
    return flare
}

function rasterize(p, f) {
    var P = p.P, cw = p.cw, ch = p.ch, cols = p.cols, rows = p.rows, n
    var fl = pose(p, f, spine), L = fl.L, flareL = fl.left, flareR = fl.right
    arc[0] = 0
    for (n = 1; n < N; n++) arc[n] = arc[n - 1] + Math.hypot(spine[n * 2] - spine[n * 2 - 2], spine[n * 2 + 1] - spine[n * 2 - 1])
    arcTotal = arc[N - 1] || 1
    var x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity
    for (n = 0; n < N; n++) { x0 = Math.min(x0, spine[n * 2]); x1 = Math.max(x1, spine[n * 2]); y0 = Math.min(y0, spine[n * 2 + 1]); y1 = Math.max(y1, spine[n * 2 + 1]) }
    var reach = L * 0.27
    var c0 = Math.max(0, Math.floor(Math.max(x0 - reach, 0) / cw)), c1 = Math.min(cols - 1, Math.floor(Math.min(x1 + reach, p.vw - 1) / cw))
    var r0 = Math.max(0, Math.floor(Math.max(y0 - reach, 0) / ch)), r1 = Math.min(rows - 1, Math.floor(Math.min(y1 + reach, p.vh - 1) / ch))
    var K2 = f.cache = f.cache || { cells: [], shade: [] }
    f.cacheCw = p.cw; f.cacheVw = p.vw; f.cacheP = P
    K2.cells.length = 0; K2.shade.length = 0
    if (c0 > c1 || r0 > r1) return
    var diag = Math.hypot(cw, ch)
    // a koi rising for food comes up toward the surface: brighter, its shadow further below it
    var depth = lerp(f.depth, 1, f.rise * 0.85)
    var Kc = P.koi[f.colour % P.koi.length], alphaBase = (P.dark ? 0.82 : 0.9) * (0.55 + 0.45 * depth) * f.seen
    // the caustic light per cell, as the water layer last worked it out (KoiPaint.water), when it is there
    var cb0 = p.causBuf && p.causBuf.length === cols * rows ? p.causBuf : null
    var finA = (P.dark ? 0.26 : 0.42) * alphaBase, finGA = (P.dark ? 0.55 : 0.6) * alphaBase
    var sdc = 1 + Math.round(depth * 2), sdr = 1 + Math.round(depth), shadeA = (P.dark ? 0.55 : 0.22) * (0.5 + 0.5 * depth) * f.seen
    var lx = -0.6, ly = -0.8, half = cw * 0.45
    // the cells this koi can cover: around each spine segment, as far as that part of the koi reaches (body, fins, tail)
    var id = ++p.markId, mark = p.mark, cand = cells, hd = diag * 0.5
    cand.length = 0
    for (n = 0; n < N - 1; n++) {
        var R = L * REACH[n] + diag * 0.5, ax = spine[n * 2], ay = spine[n * 2 + 1], bx2 = spine[n * 2 + 2], by2 = spine[n * 2 + 3]
        var sgx = bx2 - ax, sgy = by2 - ay, sl2 = sgx * sgx + sgy * sgy || 1
        var ca = Math.max(c0, Math.floor((Math.min(ax, bx2) - R) / cw)), cb = Math.min(c1, Math.floor((Math.max(ax, bx2) + R) / cw))
        var ra0 = Math.max(r0, Math.floor((Math.min(ay, by2) - R) / ch)), rb = Math.min(r1, Math.floor((Math.max(ay, by2) + R) / ch))
        for (var rr = ra0; rr <= rb; rr++) for (var cc = ca; cc <= cb; cc++) {
            var mi = rr * cols + cc
            if (mark[mi] === id) continue
            var px = cc * cw + cw / 2 - ax, py = rr * ch + ch / 2 - ay, raw = (px * sgx + py * sgy) / sl2
            var u = raw < 0 ? 0 : raw > 1 ? 1 : raw
            var ex = px - sgx * u, ey = py - sgy * u
            // finer: how far the koi reaches at this point of its length (EXT), so the empty water beside the
            // body costs one distance test and no sample(); not marked, so a neighbouring segment may still take it
            var bin = ((n + u) * 4) | 0
            var lim = L * EXT[bin > 35 ? 35 : bin] + hd
            if (ex * ex + ey * ey > lim * lim) continue
            // a cell that projects well inside its own segment has that one as its nearest: sample only it
            mark[mi] = id; cand.push(mi, n, raw > 0.04 && raw < 0.96 ? 1 : 0)
        }
    }
    for (var ci = 0; ci < cand.length; ci += 3) {
        var i = cand[ci], seg = cand[ci + 1], c = i % cols, r = (i / cols) | 0, x = c * cw, y = r * ch
        var got = cand[ci + 2] ? sample(x + cw / 2, y + ch / 2, L, flareL, flareR, seg, seg)
                               : sample(x + cw / 2, y + ch / 2, L, flareL, flareR, Math.max(0, seg - 1), Math.min(N - 2, seg + 1))
        var kind = hit.kind, across = hit.across, s = S, v = V, tx = TX, ty = TY, cover = 1
        if (got) {
            // coverage from the distance to the body's edge (upstream took five samples a cell)
            if (kind === 1 || kind === 4) cover = clamp(0.5 + (halfW(s) * L - D) / (half * 2), 0.2, 1)
            else if (kind === 2) cover = 0.8
        } else {
            // just outside the body: a faint edge cell, as upstream's sub-samples gave
            var out = D - halfW(S) * L
            if (S <= BODY_END && S > 0.02 && out < half) { got = true; kind = 1; across = 1; cover = clamp(0.45 - out / (half * 2.2), 0.2, 0.45) }
        }
        if (!got) continue
        var side = v >= 0 ? 1 : -1, tileC = 0, tA = 0, g = 32, gC = 0, gA = 0
        if (kind === 5) {
            g = lineGlyph(tx, ty).charCodeAt(0); gC = Kc.finP; gA = 0.7 * alphaBase
        } else if (kind === 2) {
            // fins and tail: see-through tiles with a ray glyph
            var fnx = -ty * side, fny = tx * side
            g = lineGlyph(hit.rs * tx + hit.ra * fnx, hit.rs * ty + hit.ra * fny).charCodeAt(0)
            tileC = Kc.finP; tA = finA * cover; gC = Kc.finGlyphP; gA = finGA
        } else {
            var nz = Math.sqrt(1 - (across > 1 ? 1 : across * across))
            // where the caustic net crosses a koi's back, its scales glint
            var gl = 0
            if (nz > 0.2) { var cl = cb0 ? cb0[i] : caus(x + cw / 2, y + ch / 2, p.t); if (cl > 0.62) { cl = cl > 0.96 ? 1 : (cl - 0.62) / 0.34; gl = cl * cl * (3 - 2 * cl) * nz } }
            var lit = 0.76 + 0.26 * nz + 0.2 * across * side * (-ty * lx + tx * ly) + 0.3 * gl
            lit = lit < 0.62 ? 0.62 : lit > 1.34 ? 1.34 : lit
            var sk = kind === 3 ? 3 : skin(f, s, v / L, across)
            // the base colour's tables: tile per lit step (1/16), glyph, glint (KoiPaint.palette)
            var tb = sk === 3 ? P.eyeT : sk === 1 ? Kc.redT : sk === 2 ? Kc.blackT : Kc.whiteT, step = Math.round(lit * 16)
            tileC = tb.tile[step]; tA = (cover >= 0.6 ? 1 : cover * 1.4) * alphaBase
            if (kind === 3) { g = 111; gC = Kc.whiteT.glyphEye; gA = 0.95 * alphaBase }
            else {
                var idx = 1 + Math.round((1.08 - step / 16) / 0.46 * 6) + (kind === 4 ? 2 : 0)
                g = RAMPC[idx < 1 ? 1 : idx > 9 ? 9 : idx]; gC = tb.glyph; gA = 0.62 * alphaBase
                if (gl > 0.5 && kind !== 4) { g = 42; gC = tb.glint; gA = (0.45 + 0.4 * gl) * alphaBase }
            }
            if (cover >= 0.6 && r + sdr < rows && c + sdc < cols) K2.shade.push((r + sdr) * cols + (c + sdc), shadeA)
        }
        K2.cells.push(i, tileC, tA, gC, gA, g)
    }
}
// drops in flight: the shadow parts from the drop and closes in again as it lands
function drops(p) {
    for (var j = 0; j < p.drops.length; j++) {
        var d = p.drops[j], u = (p.t - d.born) / d.dur
        if (u < 0 || u >= 1) continue
        var x = lerp(d.x0, d.x1, u), y = lerp(d.y0, d.y1, u), hh = 4 * u * (1 - u)
        var c = Math.floor(x / p.cw), r = Math.floor(y / p.ch), i = r * p.cols + c
        if (c < 0 || r < 0 || c >= p.cols || r >= p.rows) continue
        if (!p.tileA[i] && !p.glyphA[i]) p.touched.push(i)
        p.glyphRGB[i] = pack(p.P.dot); p.glyphA[i] = 0.9; p.glyphCode[i] = (hh > 0.4 ? "o" : ".").charCodeAt(0)
        var sc = Math.round(hh * 3), sr = Math.round(hh * 2), si = (r + sr) * p.cols + (c + sc)
        if ((sc || sr) && r + sr < p.rows && c + sc < p.cols) {
            if (p.shade[si] === 0) p.shadeList.push(si)
            p.shade[si] = Math.max(p.shade[si], p.P.dark ? 0.35 : 0.18)
        }
    }
}

// rings spreading from a dip: glyphs along the ring, a fainter second one behind; a drop or pellet makes one small ring.
// Returns the strongest ring glyph at (px, py) as ringHit { a, g } or null.
var ringHit = { a: 0, g: "" }
function ringAt(p, px, py) {
    var found = false, cw = p.cw
    for (var j = 0; j < p.rings.length; j++) {
        var g = p.rings[j], age = p.t - g.born, life = 1 - age / (g.tiny ? 0.7 : g.small ? DROP_LIFE : RING_LIFE)
        if (life <= 0 || age < 0) continue
        var dx = px - g.x, dy = py - g.y, d = Math.hypot(dx, dy)
        for (var q = 0; q < (g.small ? 1 : 2); q++) {
            var ag = age - q * 0.38
            if (ag <= 0) continue
            var R = (g.small ? ag * 34 + 4 : ag * 74 + 26) * g.k
            if (Math.abs(d - R) > cw * 0.62) continue
            var a = Math.pow(life, 1.5) * (q ? 0.32 : g.tiny ? 0.28 : g.small ? 0.45 : 0.62)
            if (!found || a > ringHit.a) { found = true; ringHit.a = a; ringHit.g = q || g.tiny ? DOT : lineGlyph(-dy, dx) }
        }
    }
    return found ? ringHit : null
}

return { frame: frame, ringAt: ringAt, pose: pose }
})()
export const frame = koiRaster.frame
export const ringAt = koiRaster.ringAt
export const pose = koiRaster.pose
