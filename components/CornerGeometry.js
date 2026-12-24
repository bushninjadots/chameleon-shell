.pragma library
.import "Geometry.js" as G

// CornerGeometry — pure SVG path generator for corner-docked modules.
// Morphs seamlessly to screen corner geometry: bevel/chamfer, pill capsule, rounded inset, concave ear, or crisp cut.

function cornerMorphSpec(cornerId, moduleCount, geom) {
    geom = geom || {}
    const ch = Math.max(Number(geom.bezelChamfer) || 0, Number(geom.chamfer) || 0)
    const r = Math.max(Number(geom.bezelRadius) || 0, Number(geom.radius) || 0)
    const cs = geom.cornerStyle || {}
    const flush = geom.flush === true
    const concave = geom.concave === true
    const explicitStyle = cs.style && cs.style !== "auto" ? String(cs.style) : ""
    const autoMode = ch > 0 ? "chamfer"
               : r >= 99 ? "pill"
               : concave ? "concave"
               : r > 0 ? "round" : "cut"
    const mode = explicitStyle || autoMode
    const hasCustomR = cs.radius !== undefined && cs.radius !== null && Number.isFinite(Number(cs.radius))
    const innerRadius = hasCustomR ? G.clamp(Number(cs.radius), 0, 120)
                      : mode === "semicircle" ? 999
                      : (r >= 99 ? 20 : r > 0 ? G.clamp(r * 1.4, 12, 22) : explicitStyle === "round" ? 14 : 0)   // ROUND was picked: a square bar must not make it square
    return {
        corner: cornerId || "tl",
        mode: mode,
        flush: flush,
        innerChamfer: ch > 0 ? G.clamp(ch * 1.35, 10, 24) : 10,
        innerRadius: innerRadius,
        outerChamfer: flush ? 0 : ch,
        outerRadius: flush ? 0 : (r >= 99 ? 14 : r),
        chamferAngle: G.clamp(Number(geom.chamferAngle) || 45, 15, 75),
        lShape: Number(moduleCount) >= 3
    }
}

function _transformPts(pts, w, h, corner) {
    const flipX = corner === "tr" || corner === "br"
    const flipY = corner === "bl" || corner === "br"
    const mapped = pts.map(p => {
        const out = {
            x: flipX ? w - p.x : p.x,
            y: flipY ? h - p.y : p.y,
            r: p.r || 0
        }
        if (p.cubic) {
            out.cubic = {
                c1x: flipX ? w - p.cubic.c1x : p.cubic.c1x,
                c1y: flipY ? h - p.cubic.c1y : p.cubic.c1y,
                c2x: flipX ? w - p.cubic.c2x : p.cubic.c2x,
                c2y: flipY ? h - p.cubic.c2y : p.cubic.c2y
            }
        }
        if (p.skipStart) out.skipStart = true
        return out
    })
    if (flipX === flipY) return mapped
    // Reverse polygon orientation while transferring any cubic segment descriptors to keep clockwise winding.
    const n = mapped.length
    const rev = new Array(n)
    for (let i = 0; i < n; i++) {
        const idx = n - 1 - i, fwdIdx = (idx - 1 + n) % n
        const src = mapped[idx], fwdSrc = mapped[fwdIdx]
        const pt = { x: src.x, y: src.y, r: src.r }
        if (fwdSrc && fwdSrc.cubic) {
            pt.cubic = {
                c1x: fwdSrc.cubic.c2x, c1y: fwdSrc.cubic.c2y,
                c2x: fwdSrc.cubic.c1x, c2y: fwdSrc.cubic.c1y
            }
        }
        rev[i] = pt
    }
    for (let i = 0; i < n; i++) {
        if (rev[i].cubic) rev[(i + 1) % n].skipStart = true
    }
    return rev
}

// the stepped border: steps in the pod's level edges, the one on the screen edge ("back") and the one facing the desktop
// ("lead"). steps: StepShape.sides, in this unflipped frame (the screen corner at the top left)
function _stepped(pts, y0, steps) {
    const out = []
    for (let i = 0; i < pts.length; i++) {
        const p = pts[i], q = pts[(i + 1) % pts.length]
        out.push(p)
        if (p.cubic || Math.abs(p.y - q.y) > 0.01 || Math.abs(p.x - q.x) < 40) continue
        const back = Math.abs(p.y - y0) < 0.01, lo = Math.min(p.x, q.x) + 2, hi = Math.max(p.x, q.x) - 2
        const got = steps(back ? "back" : "lead", lo, hi, 0).map(s => ({ x: s.u, y: back ? p.y + s.v : p.y - s.v, r: s.r }))
        out.push(...(p.x > q.x ? got.reverse() : got))
    }
    return out
}

function cornerPath(w, h, opts) {
    opts = opts || {}
    const s = Number(opts.inset) || 0
    const bw = w - s * 2, bh = h - s * 2
    if (bw <= 8 || bh <= 8) return ""
    const mode = opts.mode || "round"
    const corner = opts.corner || "tl"
    const flush = opts.flush === true
    const lim = Math.min(bw, bh)
    const ang = G.clamp(Number(opts.chamferAngle) || 45, 15, 75) * Math.PI / 180

    const x0 = s, x1 = w - s, y0 = s, y1 = h - s
    const outR = flush ? 0 : G.clamp(Number(opts.outerRadius) || 0, 0, lim * 0.4)
    const outCh = flush ? 0 : G.clamp(Number(opts.outerChamfer) || 0, 0, lim * 0.4)
    const wingR = mode === "pill" ? Math.min(14, lim * 0.35)
                : mode === "semicircle" ? (flush ? 0 : 4)
                : (mode === "chamfer" || mode === "cut") ? 0
                : G.clamp(Number(opts.outerRadius) || 8, 4, 12)

    // a far end of the pod, walked along the outline: cut like the bar's own corners, or rounded
    const cuts = mode === "chamfer" || mode === "cut"
    const end = (px, py, inX, inY, outX, outY, free, rad) => {
        const c = !cuts ? 0 : free ? Math.min(8, outCh || 8, lim * 0.25) : Math.min(8, outCh)
        return c > 0 ? [{ x: px + inX * c, y: py + inY * c, r: 0 }, { x: px + outX * c, y: py + outY * c, r: 0 }] : [{ x: px, y: py, r: rad }]
    }

    const pts = []
    if (outCh > 0) pts.push({ x: x0, y: y0 + outCh, r: 0 }, { x: x0 + outCh, y: y0, r: 0 })
    else pts.push({ x: x0, y: y0, r: outR })

    const lShape = opts.lShape === true && Number(opts.armX) > s + 8 && Number(opts.armY) > s + 8
        && Number(opts.armX) < x1 - 8 && Number(opts.armY) < y1 - 8

    if (lShape) {
        const ax = Number(opts.armX) + s * 0.25
        const ay = Number(opts.armY) + s * 0.25
        const cap = mode === "semicircle" ? Math.min(ay - y0, x1 - ax) * 0.48
                  : mode === "pill" ? Math.min(ay - y0, (x1 - ax)) * 0.45 : wingR
        const innerCh = (mode === "chamfer" || mode === "cut") ? G.clamp(Number(opts.innerChamfer) || 10, 6, 16) : 0
        const innerR = innerCh > 0 ? 0
                     : mode === "semicircle" ? G.clamp(Number(opts.innerRadius) || 24, 10, Math.max(10, Math.min(x1 - ax, y1 - ay) * 0.9))
                     : G.clamp(Number(opts.innerRadius) || 12, 0, Math.max(12, Math.min(x1 - ax, y1 - ay) * 0.75))
        pts.push(...end(x1, y0, -1, 0, 0, 1, false, flush ? 0 : cap))
        pts.push(...end(x1, ay, 0, -1, -1, 0, true, cap))
        if (innerCh > 0) pts.push({ x: ax + innerCh, y: ay, r: 0 }, { x: ax, y: ay + innerCh, r: 0 })
        else pts.push({ x: ax, y: ay, r: innerR })
        pts.push(...end(ax, y1, 0, -1, -1, 0, true, cap))
        pts.push(...end(x0, y1, 1, 0, 0, -1, false, flush ? 0 : cap))
    } else if (mode === "semicircle") {
        const K = 0.5522847
        const maxRx = bw - (flush ? 1 : wingR * 0.5), maxRy = bh - (flush ? 1 : wingR * 0.5)   // never the whole side: the two ends would meet and the arc drop out
        const reqR = (opts.innerRadius !== undefined && Number(opts.innerRadius) > 0) ? Number(opts.innerRadius) : 999
        const rx = G.clamp(reqR, 14, maxRx), ry = G.clamp(reqR, 14, maxRy)
        if (rx >= bw - 2 && ry >= bh - 2) {
            pts.push({ x: x1, y: y0, r: 0, cubic: { c1x: x1, c1y: y0 + bh * K, c2x: x0 + bw * K, c2y: y1 } })
            pts.push({ x: x0, y: y1, r: 0, skipStart: true })
        } else {
            pts.push({ x: x1, y: y0, r: flush ? 0 : wingR })
            pts.push({ x: x1, y: y1 - ry, r: 0, cubic: { c1x: x1, c1y: y1 - ry * (1 - K), c2x: x1 - rx * (1 - K), c2y: y1 } })
            pts.push({ x: x1 - rx, y: y1, r: 0, skipStart: true })
            pts.push({ x: x0, y: y1, r: flush ? 0 : wingR })
        }
    } else if (mode === "concave") {
        const d = G.clamp(lim * 0.48, 12, 26)
        pts.push({ x: x1, y: y0, r: flush ? 0 : wingR })
        pts.push({ x: x1, y: y1 - d, r: 0, cubic: { c1x: x1, c1y: y1 - d * 0.35, c2x: x1 - d * 0.35, c2y: y1 } })
        pts.push({ x: x1 - d, y: y1, r: 0, skipStart: true })
        pts.push({ x: x0, y: y1, r: flush ? 0 : wingR })
    } else if (mode === "chamfer" || mode === "cut") {
        const ch = G.clamp(Number(opts.innerChamfer) || 10, 8, lim * 0.48)
        const cy = G.clamp(ch * Math.tan(ang), 6, bh * 0.48)
        pts.push(...end(x1, y0, -1, 0, 0, 1, false, 0))
        pts.push({ x: x1, y: y1 - cy, r: 0 }, { x: x1 - ch, y: y1, r: 0 })
        pts.push(...end(x0, y1, 1, 0, 0, -1, false, 0))
    } else {
        const req = opts.innerRadius !== undefined ? Number(opts.innerRadius) : 14
        const inR = mode === "pill" ? G.clamp(lim * 0.72, 14, 24)
                  : G.clamp(Number.isFinite(req) ? req : 14, 0, lim * 0.95)
        pts.push({ x: x1, y: y0, r: flush ? 0 : wingR })
        pts.push({ x: x1, y: y1, r: inR })
        pts.push({ x: x0, y: y1, r: flush ? 0 : wingR })
    }

    return G.filleted(_transformPts(opts.steps ? _stepped(pts, y0, opts.steps) : pts, w, h, corner))
}
