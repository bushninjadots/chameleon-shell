.pragma library
.import "Geometry.js" as G

// CornerGeometry — pure SVG path generator for corner-docked modules.
// Morphs seamlessly to screen corner geometry: bevel/chamfer, pill capsule, rounded inset, concave ear, or crisp cut.

function cornerMorphSpec(cornerId, moduleCount, geom) {
    geom = geom || {}
    const ch = Math.max(Number(geom.bezelChamfer) || 0, Number(geom.chamfer) || 0)
    const r = Math.max(Number(geom.bezelRadius) || 0, Number(geom.radius) || 0)
    const flush = geom.flush === true
    const concave = geom.concave === true
    const mode = ch > 0 ? "chamfer"
               : r >= 99 ? "pill"
               : concave ? "concave"
               : r > 0 ? "round" : "cut"
    return {
        corner: cornerId || "tl",
        mode: mode,
        flush: flush,
        innerChamfer: ch > 0 ? G.clamp(ch * 1.35, 10, 24) : 10,
        innerRadius: r >= 99 ? 20 : r > 0 ? G.clamp(r * 1.4, 12, 22) : 0,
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
        const src = mapped[n - 1 - i]
        const prevSrc = mapped[(n - i) % n]
        const pt = { x: src.x, y: src.y, r: src.r }
        rev[i] = pt
        if (prevSrc && prevSrc.cubic) {
            // Segment prevSrc -> src becomes src -> prevSrc in reversed order.
            pt.cubic = {
                c1x: prevSrc.cubic.c2x, c1y: prevSrc.cubic.c2y,
                c2x: prevSrc.cubic.c1x, c2y: prevSrc.cubic.c1y
            }
        }
    }
    return rev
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
                : (mode === "chamfer" || mode === "cut") ? 0
                : G.clamp(Number(opts.outerRadius) || 8, 4, 12)

    const pts = []
    if (outCh > 0) pts.push({ x: x0, y: y0 + outCh, r: 0 }, { x: x0 + outCh, y: y0, r: 0 })
    else pts.push({ x: x0, y: y0, r: outR })

    const lShape = opts.lShape === true && Number(opts.armX) > s + 8 && Number(opts.armY) > s + 8
        && Number(opts.armX) < x1 - 8 && Number(opts.armY) < y1 - 8

    if (lShape) {
        const ax = Number(opts.armX) + s * 0.25
        const ay = Number(opts.armY) + s * 0.25
        const cap = mode === "pill" ? Math.min(ay - y0, (x1 - ax)) * 0.45 : wingR
        const innerCh = (mode === "chamfer" || mode === "cut") ? G.clamp(Number(opts.innerChamfer) || 10, 6, 16) : 0
        const innerR = innerCh > 0 ? 0 : G.clamp(Number(opts.innerRadius) || 12, 6, 18)
        pts.push({ x: x1, y: y0, r: flush ? 0 : cap })
        pts.push({ x: x1, y: ay, r: cap })
        if (innerCh > 0) pts.push({ x: ax + innerCh, y: ay, r: 0 }, { x: ax, y: ay + innerCh, r: 0 })
        else pts.push({ x: ax, y: ay, r: innerR })
        pts.push({ x: ax, y: y1, r: cap })
        pts.push({ x: x0, y: y1, r: flush ? 0 : cap })
    } else if (mode === "concave") {
        const d = G.clamp(lim * 0.48, 12, 26)
        pts.push({ x: x1, y: y0, r: flush ? 0 : wingR })
        pts.push({ x: x1, y: y1 - d, r: 0, cubic: { c1x: x1, c1y: y1 - d * 0.35, c2x: x1 - d * 0.35, c2y: y1 } })
        pts.push({ x: x1 - d, y: y1, r: 0, skipStart: true })
        pts.push({ x: x0, y: y1, r: flush ? 0 : wingR })
    } else if (mode === "chamfer" || mode === "cut") {
        const ch = G.clamp(Number(opts.innerChamfer) || 10, 8, lim * 0.48)
        const cy = G.clamp(ch * Math.tan(ang), 6, bh * 0.48)
        pts.push({ x: x1, y: y0, r: flush ? 0 : wingR })
        pts.push({ x: x1, y: y1 - cy, r: 0 }, { x: x1 - ch, y: y1, r: 0 })
        pts.push({ x: x0, y: y1, r: flush ? 0 : wingR })
    } else {
        const inR = mode === "pill" ? G.clamp(lim * 0.72, 14, 24)
                  : G.clamp(Number(opts.innerRadius) || 14, 10, lim * 0.65)
        pts.push({ x: x1, y: y0, r: flush ? 0 : wingR })
        pts.push({ x: x1, y: y1, r: inR })
        pts.push({ x: x0, y: y1, r: flush ? 0 : wingR })
    }

    return G.filleted(_transformPts(pts, w, h, corner))
}
