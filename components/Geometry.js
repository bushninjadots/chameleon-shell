.pragma library

// Geometry engine: turns parametric shape settings into an SVG path string for QtQuick.Shapes (PathSvg).
//
//   path(w, h, opts) → "M … Z"
//   opts.corners: { tl, tr, bl, br } each { radius, chamfer }   (or opts.radius / opts.chamfer for all four)
//   opts.chamferAngle: degrees (45 = equal cut; <45 = longer horizontal cut)
//   opts.skewAngle: degrees (-30..30; e.g. -16 = forward-slanted parallelogram, clamped inside bounds)
//   opts.edge: "top" | "bottom" (bottom automatically mirrors notch edges upward symmetrically)
//   opts.stepped: true adds symmetric industrial center step tabs on top & bottom edges
//   opts.notches: [{ edge:"bottom"|"top", pos:0..1 (center) or px (>1), width, depth, slope, radius }]
//   opts.inset: half the stroke width, so strokes are not clipped.

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

function cornerSpec(opts, name) {
    const c = (opts.corners && opts.corners[name]) || {}
    return {
        radius: c.radius !== undefined ? c.radius : (opts.radius || 0),
        chamfer: c.chamfer !== undefined ? c.chamfer : (opts.chamfer || 0)
    }
}

function flipEdge(e, invert) {
    const base = e || "bottom"
    if (!invert) return base
    return base === "bottom" ? "top" : "bottom"
}

// Merge notches whose inner gap is ≤ 16px into one bay; resolve pos to px centers.
function normalizeNotches(w, list, edge, invert) {
    const ns = (list || []).filter(n => flipEdge(n.edge, invert) === edge && n.width > 0 && n.depth > 0).map(n => {
        const cx = n.pos > 1 ? n.pos : n.pos * w
        const half = n.width / 2
        return { x0: clamp(cx - half, 0, w), x1: clamp(cx + half, 0, w), depth: n.depth,
                 slope: n.slope !== undefined ? n.slope : n.depth, radius: n.radius || 0 }
    }).sort((a, b) => a.x0 - b.x0)
    const out = []
    for (const n of ns) {
        const last = out[out.length - 1]
        if (last && n.x0 - last.x1 <= 16) {
            last.x1 = Math.max(last.x1, n.x1)
            last.depth = Math.max(last.depth, n.depth)
            last.slope = Math.max(last.slope, n.slope)
            last.radius = Math.max(last.radius, n.radius)
        } else out.push(Object.assign({}, n))
    }
    for (const n of out) n.slope = clamp(n.slope, 0, (n.x1 - n.x0) * 0.45)
    return out
}

function maxDepth(w, notches, edge, invert) {
    return normalizeNotches(w, notches, edge, invert).reduce((m, n) => Math.max(m, n.depth), 0)
}

// Build polygon vertices (clockwise) with a rounding radius per vertex, then emit a path with
// quadratic fillets at each vertex.
function path(w, h, opts) {
    opts = opts || {}
    const s = opts.inset || 0
    const invert = opts.invertNotches === true || opts.edge === "bottom"
    const angle = clamp(opts.chamferAngle || 45, 15, 75) * Math.PI / 180
    const skew = clamp(opts.skewAngle || 0, -30, 30)
    const top = normalizeNotches(w, opts.notches, "top", invert)
    const bottom = normalizeNotches(w, opts.notches, "bottom", invert)
    const yTop = maxDepth(w, opts.notches, "top", invert)
    const x0 = s, x1 = w - s, y0 = yTop + s, y1 = yTop + h - s
    const bw = x1 - x0, bh = y1 - y0
    if (bw <= 0 || bh <= 0) return ""

    // Parallelogram skew shifts top/bottom corners strictly inside [x0, x1] so nothing clips
    const adx = skew !== 0 ? clamp(Math.abs(Math.tan(skew * Math.PI / 180)) * bh, 0, bw * 0.32) : 0
    const tlX = skew < 0 ? x0 + adx : x0
    const trX = skew > 0 ? x1 - adx : x1
    const brX = skew < 0 ? x1 - adx : x1
    const blX = skew > 0 ? x0 + adx : x0

    const lim = Math.min(bw, bh)
    const pts = []   // { x, y, r }
    function corner(name, cx, cy, dx, dy) {
        const spec = cornerSpec(opts, name)
        const ch = adx > 0 ? 0 : clamp(spec.chamfer, 0, 0.45 * lim)
        const r = clamp(spec.radius, 0, lim / 2)
        if (ch > 0) {
            const cx2 = ch, cy2 = clamp(ch * Math.tan(angle), 0, 0.45 * lim)
            return [{ x: cx, y: cy + dy * cy2, r: r }, { x: cx + dx * cx2, y: cy, r: r }]
        }
        return [{ x: cx, y: cy, r: r }]
    }
    function cw(list, flip) { return flip ? list.reverse() : list }

    // Optional industrial "stepped" recessed center bays when no explicit notches occupy that edge
    const stepped = opts.stepped === true && bw >= 72 && bh >= 24 && adx === 0
    const stepW = Math.min(bw * 0.42, Math.max(36, bw * 0.28))
    const stepD = Math.min(4, Math.max(2, bh * 0.10))
    const stepS = stepD
    const scx = (x0 + x1) * 0.5

    // top-left → walk clockwise
    pts.push(...corner("tl", tlX, y0, 1, 1))
    if (top.length > 0) {
        for (const n of top) {
            pts.push({ x: n.x0 + s, y: y0, r: n.radius }, { x: n.x0 + s + n.slope, y: y0 - n.depth, r: n.radius },
                     { x: n.x1 - s - n.slope, y: y0 - n.depth, r: n.radius }, { x: n.x1 - s, y: y0, r: n.radius })
        }
    } else if (stepped) {
        pts.push({ x: scx - stepW * 0.5, y: y0, r: 0 }, { x: scx - stepW * 0.5 + stepS, y: y0 + stepD, r: 0 },
                 { x: scx + stepW * 0.5 - stepS, y: y0 + stepD, r: 0 }, { x: scx + stepW * 0.5, y: y0, r: 0 })
    }
    pts.push(...cw(corner("tr", trX, y0, -1, 1), true))
    pts.push(...corner("br", brX, y1, -1, -1))
    if (bottom.length > 0) {
        for (let i = bottom.length - 1; i >= 0; i--) {
            const n = bottom[i]
            pts.push({ x: n.x1 - s, y: y1, r: n.radius }, { x: n.x1 - s - n.slope, y: y1 + n.depth, r: n.radius },
                     { x: n.x0 + s + n.slope, y: y1 + n.depth, r: n.radius }, { x: n.x0 + s, y: y1, r: n.radius })
        }
    } else if (stepped) {
        pts.push({ x: scx + stepW * 0.5, y: y1, r: 0 }, { x: scx + stepW * 0.5 - stepS, y: y1 - stepD, r: 0 },
                 { x: scx - stepW * 0.5 + stepS, y: y1 - stepD, r: 0 }, { x: scx - stepW * 0.5, y: y1, r: 0 })
    }
    pts.push(...cw(corner("bl", blX, y1, 1, -1), true))

    return filleted(pts)
}

// Emit a closed path through vertices { x, y, r } with a quadratic fillet of radius r at each vertex.
function filleted(pts) {
    const P = pts.filter((p, i) => { const q = pts[(i + pts.length - 1) % pts.length]; return Math.abs(p.x - q.x) > 0.01 || Math.abs(p.y - q.y) > 0.01 })
    const n = P.length
    if (n < 3) return ""
    const f = v => Math.round(v * 100) / 100
    let d = ""
    for (let i = 0; i < n; i++) {
        const p = P[i], a = P[(i + n - 1) % n], b = P[(i + 1) % n]
        const la = Math.hypot(p.x - a.x, p.y - a.y), lb = Math.hypot(b.x - p.x, b.y - p.y)
        const r = Math.min(p.r || 0, la / 2, lb / 2)
        if (r < 0.5) { d += (i === 0 ? "M " : " L ") + f(p.x) + " " + f(p.y); continue }
        const ax = p.x + (a.x - p.x) * r / la, ay = p.y + (a.y - p.y) * r / la
        const bx = p.x + (b.x - p.x) * r / lb, by = p.y + (b.y - p.y) * r / lb
        d += (i === 0 ? "M " : " L ") + f(ax) + " " + f(ay) + " Q " + f(p.x) + " " + f(p.y) + " " + f(bx) + " " + f(by)
    }
    return d + " Z"
}

// Inner window cutout of the unibody bezel (CHAM-24): rectangle x0,y0 → x1,y1 whose corners take
// opts.radius or opts.chamfer, with bar notches extruded INTO the cutout from the top / bottom rim.
//   opts.barX / opts.barW: the bar box the notch `pos` values are relative to (same as DynamicBar's)
//   opts.topNotches: the top bar's notches (edge "bottom"); opts.bottomNotches: the bottom bar's (mirrored)
//   opts.grow: push every edge out into the frame by this many px (second bevel line)
function cutoutPath(x0, y0, x1, y1, opts) {
    opts = opts || {}
    const g = opts.grow || 0
    x0 -= g; y0 -= g; x1 += g; y1 += g
    if (x1 - x0 <= 20 || y1 - y0 <= 20) return ""
    const lim = Math.min(x1 - x0, y1 - y0) * 0.2
    const ch = clamp(opts.chamfer || 0, 0, lim) > 0 ? clamp(opts.chamfer, 0, lim) + g * 0.414 : 0
    const r = ch > 0 ? 0 : (clamp(opts.radius || 0, 0, lim) > 0 ? clamp(opts.radius, 0, lim) + g : 0)
    const bx = opts.barX || 0, bw = opts.barW || 0
    const shift = n => ({ x0: bx + n.x0 + g * 0.5, x1: bx + n.x1 - g * 0.5, depth: n.depth, slope: n.slope, radius: n.radius })
    const top = bw > 0 ? normalizeNotches(bw, opts.topNotches, "bottom", false).map(shift) : []
    const bot = bw > 0 ? normalizeNotches(bw, opts.bottomNotches, "top", true).map(shift) : []
    const pts = []
    if (ch > 0) pts.push({ x: x0, y: y0 + ch }, { x: x0 + ch, y: y0 })
    else pts.push({ x: x0, y: y0, r: r })
    for (const n of top)
        pts.push({ x: n.x0, y: y0, r: n.radius }, { x: n.x0 + n.slope, y: y0 + n.depth, r: n.radius },
                 { x: n.x1 - n.slope, y: y0 + n.depth, r: n.radius }, { x: n.x1, y: y0, r: n.radius })
    if (ch > 0) pts.push({ x: x1 - ch, y: y0 }, { x: x1, y: y0 + ch }, { x: x1, y: y1 - ch }, { x: x1 - ch, y: y1 })
    else pts.push({ x: x1, y: y0, r: r }, { x: x1, y: y1, r: r })
    for (let i = bot.length - 1; i >= 0; i--) {
        const n = bot[i]
        pts.push({ x: n.x1, y: y1, r: n.radius }, { x: n.x1 - n.slope, y: y1 - n.depth, r: n.radius },
                 { x: n.x0 + n.slope, y: y1 - n.depth, r: n.radius }, { x: n.x0, y: y1, r: n.radius })
    }
    if (ch > 0) pts.push({ x: x0 + ch, y: y1 }, { x: x0, y: y1 - ch })
    else pts.push({ x: x0, y: y1, r: r })
    return filleted(pts)
}

// 45° diagonal corner bridge ticks connecting outer double-bevel stroke to the inner bevel
function bevelBridgePath(w, h, outerInset, innerInset, opts) {
    opts = opts || {}
    const invert = opts.invertNotches === true || opts.edge === "bottom"
    const yTop = maxDepth(w, opts.notches, "top", invert)
    const x0 = outerInset, x1 = w - outerInset
    const y0 = yTop + outerInset, y1 = yTop + h - outerInset
    const ix0 = innerInset, ix1 = w - innerInset
    const iy0 = yTop + innerInset, iy1 = yTop + h - innerInset
    if (ix1 - ix0 < 12 || iy1 - iy0 < 12) return ""
    const f = v => Math.round(v * 100) / 100
    const ch = Math.max(0, opts.chamfer || 0)
    if (ch > 2) {
        // bridge midpoints of the 4 chamfer diagonals
        const c = Math.min(ch, Math.min(w, h) * 0.45) * 0.5
        return [
            "M " + f(x0 + c) + " " + f(y0 + c) + " L " + f(ix0 + c) + " " + f(iy0 + c),
            "M " + f(x1 - c) + " " + f(y0 + c) + " L " + f(ix1 - c) + " " + f(iy0 + c),
            "M " + f(x1 - c) + " " + f(y1 - c) + " L " + f(ix1 - c) + " " + f(iy1 - c),
            "M " + f(x0 + c) + " " + f(y1 - c) + " L " + f(ix0 + c) + " " + f(iy1 - c)
        ].join(" ")
    }
    return [
        "M " + f(x0) + " " + f(y0) + " L " + f(ix0) + " " + f(iy0),
        "M " + f(x1) + " " + f(y0) + " L " + f(ix1) + " " + f(iy0),
        "M " + f(x1) + " " + f(y1) + " L " + f(ix1) + " " + f(iy1),
        "M " + f(x0) + " " + f(y1) + " L " + f(ix0) + " " + f(iy1)
    ].join(" ")
}
