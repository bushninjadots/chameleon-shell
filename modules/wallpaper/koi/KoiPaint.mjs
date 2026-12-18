// KoiPaint — the colours, the glyph atlas and the pond drawn on a QML Context2D (main thread).
// Ported from ASCII Koi by pursurer — https://github.com/pursurer/ascii-koi (MIT licence, see LICENSE-ascii-koi beside
// this file). Technique informed by stackedlol/ascii-sharks (MIT). Changes for Chameleon: ES modules for a WorkerScript,
// QML Context2D with a glyph atlas, Theme colours, no clock/title.
// The worker (KoiWorker.mjs) does the simulation and works out every cell; this file only replays its frame: shadows
// and tiles as batched rect fills, glyphs as stamps from a glyph atlas (drawImage is ~15x cheaper than fillText in
// Context2D), then the food, bubbles and the cat paw. palette() is pure and shared with the worker.
import * as KoiMathNS from "./KoiMath.mjs"
import * as KoiEngineNS from "./KoiEngine.mjs"

// The body runs inside one closure: QML's JS engine reaches a module's own top-level var / function names by a slow
// lookup (measured ~10x a closure local in the worker), so everything is a closure local and only the API is exported.
const koiPaint = (function () {
"use strict"
var DEG = KoiMathNS.DEG, DOT = KoiMathNS.DOT, FLOAT = KoiMathNS.FLOAT, HAND = KoiMathNS.HAND, LEG = KoiMathNS.LEG, SINKING = KoiMathNS.SINKING, TOES = KoiMathNS.TOES, clamp = KoiMathNS.clamp, css = KoiMathNS.css, hsl = KoiMathNS.hsl, lerp = KoiMathNS.lerp, mixC = KoiMathNS.mixC, mul = KoiMathNS.mul, pack = KoiMathNS.pack, pawPose = KoiEngineNS.pawPose, tipOf = KoiEngineNS.tipOf
// the glyphs a cell can show, by atlas column
const GLYPHS = [".", ":", "-", "=", "+", "*", "#", "%", "@", "o", "~", "|", "/", "\\", DOT, DEG]
const COL = {}
for (let j = 0; j < GLYPHS.length; j++) COL[GLYPHS[j].charCodeAt(0)] = j
function glyphCol(code) { const c = COL[code]; return c === undefined ? -1 : c }

// one base colour as packed ints: its tile at each lit step (lit × 16, 0..24), its glyph colour and its glint
function tables(base, glyphK, glint) {
    const t = { tile: [], glyph: pack(mul(base, glyphK)), glint: pack(mixC(base, glint, 0.75)) }
    for (let j = 0; j <= 24; j++) t.tile.push(pack(mul(base, j / 16)))
    return t
}

// colours: water, ink (Theme rgb 0..255), dark, cfg = ProceduralCatalog koi block (schemes + fixed colours as HSL).
// P.rows lists every glyph colour (packed): the atlas has one row per colour, rowOf maps a colour to its row.
function palette(water, ink, dark, cfg) {
    const fx = cfg.fixed, f = k => hsl(fx[k][dark ? 0 : 1])
    const P = { dark: dark, water: water, ink: ink, dot: ink, eye: f("eye"), food: f("food"), foodTop: f("foodTop"),
                fur: f("fur"), tex: f("tex"), rim: f("rim"), glint: hsl([0, 0, 1]), koi: [], rows: [], rowOf: {} }
    for (let i = 0; i < cfg.schemes.length; i++) {
        const s = cfg.schemes[i], white = hsl(s.white), red = hsl(s.red)
        let black = hsl(s.black)
        if (dark) black = mul(black, 0.8)
        const finC = dark ? mixC(white, water, 0.25) : mixC(water, black, 0.34)
        const k = { red: red, white: white, black: black, fin: finC, finP: pack(finC), finGlyphP: pack(mul(finC, dark ? 1.1 : 0.8)),
                    redT: tables(red, dark ? 1.35 : 0.5, P.glint), whiteT: tables(white, dark ? 0.55 : 0.5, P.glint),
                    blackT: tables(black, dark ? 1.35 : 0.5, P.glint) }
        k.whiteT.glyphEye = pack(white)
        P.koi.push(k)
    }
    P.eyeT = tables(P.eye, 1, P.glint)
    // every tile colour has a small id, so the worker buckets tiles in a dense array (KoiScene.encode)
    P.tileOf = {}; P.tileList = []
    const addTile = c => { if (P.tileOf[c] === undefined) { P.tileOf[c] = P.tileList.length; P.tileList.push(c) } }
    for (const k of P.koi) { addTile(k.finP); for (const t of [k.redT, k.whiteT, k.blackT]) t.tile.forEach(addTile) }
    P.eyeT.tile.forEach(addTile)
    const add = c => { if (P.rowOf[c] === undefined) { P.rowOf[c] = P.rows.length; P.rows.push(c) } }
    add(pack(ink))
    for (const k of P.koi) for (const c of [k.finP, k.finGlyphP, k.whiteT.glyphEye, k.redT.glyph, k.whiteT.glyph, k.blackT.glyph, k.redT.glint, k.whiteT.glint, k.blackT.glint]) add(c)
    P.waterCss = css(pack(water)); P.dotCss = css(pack(ink))
    P.shadeCss = dark ? css(0) : css(pack(mul(water, 0.55)))
    return P
}

// glyph size: upstream draws at 0.74 of the row height, semibold
function font(ch, family, k) { return "600 " + Math.max(4, Math.round(ch * 0.74 * (k || 1))) + "px \"" + family + "\", monospace" }

// the atlas: GLYPHS.length columns × P.rows.length rows of cw × ch cells, each glyph centred in its cell
function atlasSize(P, cw, ch) { return { w: Math.ceil(GLYPHS.length * cw), h: Math.ceil(P.rows.length * ch) } }
function drawAtlas(ctx, P, cw, ch, family) {
    const s = atlasSize(P, cw, ch)
    ctx.reset()
    ctx.clearRect(0, 0, s.w, s.h)
    ctx.font = font(ch, family)
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    for (let r = 0; r < P.rows.length; r++) {
        ctx.fillStyle = css(P.rows[r])
        for (let c = 0; c < GLYPHS.length; c++) ctx.fillText(GLYPHS[c], c * cw + cw / 2, r * ch + ch / 2)
    }
}

// the water layer: opaque pond colour, then the caustic glyphs the worker listed: [aQ, n, (cell, col) × n]*
function water(ctx, v, list, atlas) {
    ctx.globalAlpha = 1
    ctx.fillStyle = v.P.waterCss
    ctx.fillRect(0, 0, v.vw, v.vh)
    if (!list || !atlas) return
    const cw = v.cw, ch = v.ch, cols = v.cols
    for (let j = 0; j < list.length;) {
        ctx.globalAlpha = list[j] / 24
        const n = list[j + 1]
        j += 2
        for (let e = 0; e < n; e++, j += 2) {
            const i = list[j]
            ctx.drawImage(atlas, list[j + 1] * cw, 0, cw, ch, (i % cols) * cw, ((i / cols) | 0) * ch, cw, ch)
        }
    }
    ctx.globalAlpha = 1
}

// the living layer, transparent: frame = the worker's { shade, tiles, glyphs, food, bubbles, paws }
function life(ctx, v, fr, atlas, family, marksImg) {
    const P = v.P, cw = v.cw, ch = v.ch, cols = v.cols
    ctx.clearRect(0, 0, v.vw, v.vh)
    if (!fr) return
    let j, n, e, i
    // shadows on the pond floor: [aQ, n, cell × n]*
    const sh = fr.shade
    ctx.fillStyle = P.shadeCss
    for (j = 0; j < sh.length;) {
        ctx.globalAlpha = sh[j] / 24; n = sh[j + 1]; j += 2
        ctx.beginPath()
        for (e = 0; e < n; e++, j++) { i = sh[j]; ctx.rect((i % cols) * cw, ((i / cols) | 0) * ch, cw, ch) }
        ctx.fill()
    }
    // tiles, inset a little so the cells read as cells: [colour, aQ, n, cell × n]*
    const tl = fr.tiles, gap = Math.max(0.5, cw * 0.05)
    for (j = 0; j < tl.length;) {
        ctx.fillStyle = css(tl[j]); ctx.globalAlpha = tl[j + 1] / 24; n = tl[j + 2]; j += 3
        ctx.beginPath()
        for (e = 0; e < n; e++, j++) { i = tl[j]; ctx.rect((i % cols) * cw + gap, ((i / cols) | 0) * ch + gap, cw - 2 * gap, ch - 2 * gap) }
        ctx.fill()
    }
    // glyphs (rings, wake, koi, drops): [aQ, n, (cell, row, col) × n]*
    const gl = fr.glyphs
    if (atlas) for (j = 0; j < gl.length;) {
        ctx.globalAlpha = gl[j] / 24; n = gl[j + 1]; j += 2
        for (e = 0; e < n; e++, j += 3) {
            i = gl[j]
            ctx.drawImage(atlas, gl[j + 2] * cw, gl[j + 1] * ch, cw, ch, (i % cols) * cw, ((i / cols) | 0) * ch, cw, ch)
        }
    }
    food(ctx, v, fr, family)
    for (j = 0; j < fr.paws.length; j++) paw(ctx, v, fr.paws[j], family, marksImg)
    ctx.globalAlpha = 1
}

// GPU path (KoiGpuView): only what koi-pond.frag does not draw — the food, bubbles and the cat paw, on a transparent canvas
function extras(ctx, v, fr, family, marksImg) {
    ctx.clearRect(0, 0, v.vw, v.vh)
    if (!fr) return
    food(ctx, v, fr, family)
    for (let j = 0; j < fr.paws.length; j++) paw(ctx, v, fr.paws[j], family, marksImg)
    ctx.globalAlpha = 1
}

// GPU path: the box (x0, y0, x1, y1) the food, bubbles and paws of a frame draw in, shadows and fur edge included
function extrasBox(v, fr) {
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity
    const grow = (x, y, m) => { x0 = Math.min(x0, x - m); y0 = Math.min(y0, y - m); x1 = Math.max(x1, x + m); y1 = Math.max(y1, y + m) }
    const m = 6 * Math.max(v.cw, v.ch)
    for (const q of fr.food) { grow(q.x0, q.y0, m); grow(q.x, q.y, m) }
    for (const b of fr.bubbles) grow(b.x, b.y, 2 * v.ch)
    for (const w of fr.paws) {
        const s = pawPose({ t: v.t }, w), ka = s.k * (1 - 0.16 * s.squash), ks = s.k * (1 + 0.16 * s.squash)
        for (const al of [-w.leg - 1, 17]) for (const sd of [-13, 13])
            grow(s.cx + s.ux * al * ka + s.vx * sd * ks, s.cy + s.uy * al * ka + s.vy * sd * ks, m + 10 * v.cw)
    }
    return [x0, y0, x1, y1]
}

// GPU path: the wake, rings and drops (KoiScene.encode(p, true)) into the cols × rows overlay texture koi-pond.frag
// reads, one pixel per cell: r = (over × 16 + glyph) × 8, g = alpha step × 10, b = shadow step × 10 (added on top)
function overlay(ctx, cols, rows, fr) {
    ctx.globalCompositeOperation = "source-over"
    ctx.globalAlpha = 1
    ctx.clearRect(0, 0, cols, rows)
    if (!fr) return
    let j, e, i, n
    const gl = fr.glyphs
    for (j = 0; j < gl.length;) {
        const key = gl[j], code = (key / 25) | 0
        n = gl[j + 1]; j += 2
        ctx.fillStyle = css(((code * 8) << 16) | (((key % 25) * 10) << 8))
        ctx.beginPath()
        for (e = 0; e < n; e++, j++) { i = gl[j]; ctx.rect(i % cols, (i / cols) | 0, 1, 1) }
        ctx.fill()
    }
    const sh = fr.shade
    if (!sh.length) return
    ctx.globalCompositeOperation = "lighter"
    for (j = 0; j < sh.length;) {
        ctx.fillStyle = css(sh[j] * 10)
        n = sh[j + 1]; j += 2
        ctx.beginPath()
        for (e = 0; e < n; e++, j++) { i = sh[j]; ctx.rect(i % cols, (i / cols) | 0, 1, 1) }
        ctx.fill()
    }
    ctx.globalCompositeOperation = "source-over"
}

// GPU path: the markings table (KoiGpu.lut runs [koi, row, col, length, value]*), r = red, g = black
function lut(ctx, w, h, rowsPer, runs) {
    ctx.reset()
    ctx.clearRect(0, 0, w, h)
    ctx.fillStyle = "rgb(0,0,0)"
    ctx.fillRect(0, 0, w, h)
    if (!runs) return
    for (let j = 0; j < runs.length; j += 5) {
        ctx.fillStyle = runs[j + 4] === 2 ? "rgb(0,255,0)" : "rgb(255,0,0)"
        ctx.fillRect(runs[j + 2], runs[j] * rowsPer + runs[j + 1], runs[j + 3], 1)
    }
}

// a pellet is a small warm-brown block with a lighter top edge and a shadow; in the air it is bigger, its shadow lags
function food(ctx, v, fr, family) {
    if (!fr.food.length && !fr.bubbles.length) return
    const P = v.P, t = fr.t, pw = v.cw * 0.62, ph = v.ch * 0.48, body = css(pack(P.food)), top = css(pack(P.foodTop))
    for (const q of fr.food) {
        if (t < q.born || q.eaten >= 0) continue
        let x = q.x, y = q.y, hh = 0, a = 1, big = 1
        if (!q.landed) { const u = clamp((t - q.born) / (q.land - q.born), 0, 1); x = lerp(q.x0, q.x, u); y = lerp(q.y0, q.y, u); hh = 4 * u * (1 - u); big = 1 + 0.9 * (1 - u) }
        else {
            const age = t - q.land
            a = 1 - clamp((age - FLOAT) / SINKING, 0, 1)
            hh = age < 0.3 ? 0.25 * Math.sin(age / 0.3 * Math.PI) : 0
        }
        const w = pw * big, h = ph * big, X = Math.round(x - w / 2), Y = Math.round(y - h / 2)
        ctx.globalAlpha = a * (P.dark ? 0.55 : 0.28); ctx.fillStyle = P.shadeCss
        ctx.fillRect(Math.round(X + pw * (0.7 + hh * 5)), Math.round(Y + ph * (0.8 + hh * 4)), Math.round(w), Math.round(h))
        ctx.globalAlpha = a * (q.landed && t - q.land > FLOAT * 0.6 ? 0.85 : 1); ctx.fillStyle = body
        ctx.fillRect(X, Y, Math.round(w), Math.round(h))
        ctx.fillStyle = top
        ctx.fillRect(X, Y, Math.round(w), Math.max(1, Math.round(h * 0.34)))
    }
    // a gulp leaves bubbles: o, then a degree sign, then a dot (few, so plain text)
    if (fr.bubbles.length) {
        ctx.font = font(v.ch, family)
        ctx.textAlign = "center"; ctx.textBaseline = "middle"
        ctx.fillStyle = P.dotCss
        for (const b of fr.bubbles) {
            const u = (t - b.born) / 0.75
            if (u < 0 || u >= 1) continue
            ctx.globalAlpha = 0.85 * (1 - u * u)
            ctx.fillText(u < 0.35 ? "o" : u < 0.7 ? DEG : DOT, b.x, b.y - u * v.ch * 0.8)
        }
    }
}

// The paw's marks as stamps (fillText costs ~50 µs a glyph on the GUI thread, ~200 marks a frame): a small atlas of
// PAW_GLYPHS in the paw's mark colours (wet rim, dry rim, texture, dot), half a cell each, drawn once per palette
const PAW_GLYPHS = [":", "#", "%", "~"]
function pawCell(cw, ch) { return { w: Math.ceil(cw / 2), h: Math.ceil(ch / 2) } }
function pawAtlasSize(cw, ch) { const c = pawCell(cw, ch); return { w: c.w * PAW_GLYPHS.length, h: c.h * 4 } }
function pawInks(P) {
    return [css(pack(mixC(P.rim, P.water, 0.3))), css(pack(P.rim)), css(pack(P.tex)), P.dotCss]
}
function drawPawAtlas(ctx, P, cw, ch, family) {
    const c = pawCell(cw, ch), s = pawAtlasSize(cw, ch), inks = pawInks(P)
    ctx.reset()
    ctx.clearRect(0, 0, s.w, s.h)
    ctx.font = font(ch / 2, family, 0.8 / 0.74)
    ctx.textAlign = "center"
    ctx.textBaseline = "middle"
    for (let r = 0; r < inks.length; r++) {
        ctx.fillStyle = inks[r]
        for (let g = 0; g < PAW_GLYPHS.length; g++) ctx.fillText(PAW_GLYPHS[g], g * c.w + c.w / 2, r * c.h + c.h / 2)
    }
}

// The paw, drawn the way the cat is: in cells half the pond's size, black fur edged with ':' and a little '#%' texture.
// In paw units al runs toward the toes and sd across: a round little hand on a round leg, four toes as faint arcs.
function smin(a, b, m) { const q = Math.max(m - Math.abs(a - b), 0) / m; return Math.min(a, b) - q * q * m / 4 }
function paw(ctx, v, w, family, marksImg) {
    const P = v.P, pose = pawPose({ t: v.t }, w), ux = pose.ux, uy = pose.uy, vx = pose.vx, vy = pose.vy, cx = pose.cx, cy = pose.cy
    const k = pose.k, h = pose.h, sink = pose.sink, curl = pose.curl, seen = pose.seen
    // squashed as it pushes in, stretched as it shoots and flicks
    const ka = k * (1 - 0.16 * pose.squash), ks = k * (1 + 0.16 * pose.squash)
    const cb = tipOf(pose) - HAND * 1.08, toe = 2.5 + 0.3 * curl, ring = HAND - toe - 1.1
    let dist = 0
    const part = (al, sd) => {
        const leg = (al > cb ? Math.hypot(al - cb, sd) : Math.abs(sd)) - LEG, hand = Math.hypot((al - cb) / 1.08, sd) - HAND
        dist = smin(leg, hand, 6)
        return dist > 0 ? -1 : al < -6 ? 0 : 1
    }
    const fw = v.cw / 2, fh = v.ch / 2
    let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity
    for (const al of [-w.leg - 1, 16]) for (const sd of [-11.5, 11.5]) {
        const bx = cx + ux * al * ka + vx * sd * ks, by = cy + uy * al * ka + vy * sd * ks
        x0 = Math.min(x0, bx); x1 = Math.max(x1, bx); y0 = Math.min(y0, by); y1 = Math.max(y1, by)
    }
    const i0 = Math.max(0, Math.floor(x0 / fw)), i1 = Math.min(Math.ceil(v.vw / fw), Math.ceil(x1 / fw))
    const j0 = Math.max(0, Math.floor(y0 / fh)), j1 = Math.min(Math.ceil(v.vh / fh), Math.ceil(y1 / fh))
    const nc = i1 - i0 + 1, nr = j1 - j0 + 1
    if (nc <= 0 || nr <= 0) return
    // each cell takes the part under its samples; a cell only partly covered is drawn fainter, so the toes stay round
    const g = new Int8Array(nc * nr).fill(-1), A = new Float32Array(nc * nr), C = new Float32Array(nc * nr)
    const reachCell = 0.6 * Math.hypot(fw, fh) / Math.min(ka, ks) + 0.3
    const alOf = (x, y) => ((x - cx) * ux + (y - cy) * uy) / ka, sdOf = (x, y) => ((x - cx) * vx + (y - cy) * vy) / ks
    let i, j
    for (j = 0; j < nr; j++) for (i = 0; i < nc; i++) {
        const x = (i0 + i) * fw, y = (j0 + j) * fh, ac = alOf(x + fw / 2, y + fh / 2), sc = sdOf(x + fw / 2, y + fh / 2)
        A[j * nc + i] = ac
        if (ac < -w.leg - 1 || ac > 17 || Math.abs(sc) > 13) continue
        const vc = part(ac, sc)
        if (Math.abs(dist) > reachCell) { g[j * nc + i] = vc; C[j * nc + i] = vc >= 0 ? 1 : 0; continue }
        let n = 0, top = -1
        for (let qa = 1; qa < 6; qa += 2) for (let qb = 1; qb < 6; qb += 2) {
            const sx = x + qa / 6 * fw, sy = y + qb / 6 * fh, pv = part(alOf(sx, sy), sdOf(sx, sy))
            if (pv >= 0) { n++; if (top < 0 || pv > 1) top = pv }
        }
        g[j * nc + i] = n >= 5 ? top : n ? -2 : -1
        C[j * nc + i] = n / 9
    }
    const at = (a, b) => a < 0 || b < 0 || a >= nc || b >= nr ? -1 : Math.max(-1, g[b * nc + a])
    const wl = sink > 0 ? tipOf(pose) + 2 - 8 * sink : Infinity, halfU = 0.5 * (Math.abs(ux) * fw + Math.abs(uy) * fh) / ka
    // the foreleg fades out toward the bank the cat sits on
    const fade = al => al < -8 ? Math.pow(Math.max(0, 1 - (-8 - al) / (w.leg - 8)), 1.5) : 1
    // the shadow falls on the water, offset more while the paw is high
    const ox = fw * (2 + Math.round(h * 8)), oy = fh * (2 + Math.round(h * 6))
    ctx.globalAlpha = (P.dark ? 0.5 : 0.24) * (1 - 0.5 * h) * seen
    ctx.fillStyle = P.shadeCss
    ctx.beginPath()
    for (j = 0; j < nr; j++) for (i = 0; i < nc; i++) {
        const v0 = g[j * nc + i], al0 = A[j * nc + i]
        if (v0 >= 0 && fade(al0) > 0.4 && al0 < wl) ctx.rect((i0 + i) * fw + ox, (j0 + j) * fh + oy, fw, fh)
    }
    ctx.fill()
    // on dark water the fur catches a little light along its edge; toes under the surface are seen through the water
    const lit = P.dark ? mixC(P.fur, P.rim, 0.22) : P.fur
    const wet = [P.fur, P.rim, lit].map(c => css(pack(mixC(c, P.water, 0.3)))), dry = [P.fur, P.rim, lit].map(c => css(pack(c)))
    const marks = [], solid = []
    for (j = 0; j < nr; j++) for (i = 0; i < nc; i++) {
        const v1 = g[j * nc + i], al = A[j * nc + i], under = al > wl, fd = fade(al)
        if (v1 === -1 || fd <= 0) continue
        const X = Math.round((i0 + i) * fw), Y = Math.round((j0 + j) * fh), W = Math.round((i0 + i + 1) * fw) - X, H = Math.round((j0 + j + 1) * fh) - Y
        const pal = under ? wet : dry
        const edge = at(i - 1, j) < 0 || at(i + 1, j) < 0 || at(i, j - 1) < 0 || at(i, j + 1) < 0
        if (v1 === -2) { ctx.globalAlpha = C[j * nc + i] * 1.3 * fd * seen; ctx.fillStyle = pal[0]; ctx.fillRect(X, Y, W, H); continue }
        if (!under && fd === 1 && !edge) solid.push(X, Y, W, H)
        else { ctx.globalAlpha = (under ? 0.8 : 1) * fd * seen; ctx.fillStyle = edge ? pal[2] : pal[0]; ctx.fillRect(X, Y, W, H) }
        const gx = X + fw / 2, gy = Y + fh / 2
        // [alpha, ink (pawInks), glyph (PAW_GLYPHS), x, y]
        if (sink > 0 && Math.abs(al - wl) < halfU) marks.push(0.7, 3, 3, gx, gy)
        else if (edge) marks.push((P.dark ? 0.9 : 0.55) * fd, under ? 0 : 1, 0, gx, gy)
        else if (!under && ((i0 + i) * 7 + (j0 + j) * 13) % 4 === 0) marks.push(0.45 * fd, 2, (i0 + i + j0 + j) % 3 ? 1 : 2, gx, gy)
    }
    // the plain fur in one fill, then the glyphs (a paw is brief, so plain text)
    ctx.globalAlpha = seen; ctx.fillStyle = dry[0]
    ctx.beginPath()
    for (i = 0; i < solid.length; i += 4) ctx.rect(solid[i], solid[i + 1], solid[i + 2], solid[i + 3])
    ctx.fill()
    if (marksImg) {
        const c = pawCell(v.cw, v.ch)
        for (i = 0; i < marks.length; i += 5) {
            ctx.globalAlpha = marks[i] * seen
            ctx.drawImage(marksImg, marks[i + 2] * c.w, marks[i + 1] * c.h, c.w, c.h, marks[i + 3] - c.w / 2, marks[i + 4] - c.h / 2, c.w, c.h)
        }
    } else {
        const inks = pawInks(P)
        ctx.font = font(fh, family, 0.8 / 0.74)
        ctx.textAlign = "center"; ctx.textBaseline = "middle"
        for (i = 0; i < marks.length; i += 5) { ctx.globalAlpha = marks[i] * seen; ctx.fillStyle = inks[marks[i + 1]]; ctx.fillText(PAW_GLYPHS[marks[i + 2]], marks[i + 3], marks[i + 4]) }
    }
    // the four toes: four faint arcs along the tip
    ctx.lineCap = "round"
    ctx.lineWidth = Math.max(0.8, 0.11 * k)
    ctx.strokeStyle = dry[1]
    for (const th of TOES) {
        const c = Math.cos(th), s = Math.sin(th), tal = cb + ring * c * 1.08, tsd = ring * s
        const tx = cx + ux * tal * ka + vx * tsd * ks, ty = cy + uy * tal * ka + vy * tsd * ks, phi = Math.atan2(uy * c + vy * s, ux * c + vx * s)
        ctx.globalAlpha = (tal + toe > wl ? 0.3 : 0.5) * seen
        ctx.beginPath(); ctx.moveTo(tx + Math.cos(phi - 1.05) * toe * k, ty + Math.sin(phi - 1.05) * toe * k)
        ctx.arc(tx, ty, toe * k, phi - 1.05, phi + 1.05, false); ctx.stroke()
    }
    ctx.globalAlpha = 1
}

return { GLYPHS: GLYPHS, glyphCol: glyphCol, palette: palette, font: font, atlasSize: atlasSize, drawAtlas: drawAtlas, water: water, life: life,
         extras: extras, extrasBox: extrasBox, overlay: overlay, lut: lut, pawAtlasSize: pawAtlasSize, drawPawAtlas: drawPawAtlas }
})()
export const GLYPHS = koiPaint.GLYPHS
export const glyphCol = koiPaint.glyphCol
export const palette = koiPaint.palette
export const font = koiPaint.font
export const atlasSize = koiPaint.atlasSize
export const drawAtlas = koiPaint.drawAtlas
export const water = koiPaint.water
export const life = koiPaint.life
export const extras = koiPaint.extras
export const extrasBox = koiPaint.extrasBox
export const pawAtlasSize = koiPaint.pawAtlasSize
export const drawPawAtlas = koiPaint.drawPawAtlas
export const overlay = koiPaint.overlay
export const lut = koiPaint.lut
