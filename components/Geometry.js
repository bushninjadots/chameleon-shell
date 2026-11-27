.pragma library

// Geometry engine: turns parametric shape settings into an SVG path string for QtQuick.Shapes (PathSvg).
//
//   path(w, h, opts) → "M … Z"
//   opts.corners: { tl, tr, bl, br } each { radius, chamfer }   (or opts.radius / opts.chamfer for all four)
//   opts.chamferAngle: degrees (45 = equal cut; <45 = longer horizontal cut)
//   opts.notches: [{ edge:"bottom"|"top", pos:0..1 (center) or px (>1), width, depth, slope, radius }]
//       A notch is a tab that sticks OUT of the edge by `depth` (as in the Figma cockpit bar).
//       `h` is the body height; the caller adds max notch depth to the item height.
//   inset: half the stroke width, so strokes are not clipped.
//
// Clamping (Figma: "Radius ≤ min(value, width/2, height/2)"; chamfer ≤ 0.45 of the side):
// every vertex rounding is also limited to half of its two adjacent edges, so shapes never invert.

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

function cornerSpec(opts, name) {
    const c = (opts.corners && opts.corners[name]) || {}
    return {
        radius: c.radius !== undefined ? c.radius : (opts.radius || 0),
        chamfer: c.chamfer !== undefined ? c.chamfer : (opts.chamfer || 0)
    }
}

// Merge notches whose inner gap is ≤ 16px into one bay; resolve pos to px centers.
function normalizeNotches(w, list, edge) {
    const ns = (list || []).filter(n => (n.edge || "bottom") === edge && n.width > 0 && n.depth > 0).map(n => {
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
    // keep slopes valid: the flat part of a tab must not be negative
    for (const n of out) n.slope = clamp(n.slope, 0, (n.x1 - n.x0) * 0.45)
    return out
}

function maxDepth(w, notches, edge) {
    return normalizeNotches(w, notches, edge).reduce((m, n) => Math.max(m, n.depth), 0)
}

// Build polygon vertices (clockwise) with a rounding radius per vertex, then emit a path with
// quadratic fillets at each vertex.
function path(w, h, opts) {
    opts = opts || {}
    const s = opts.inset || 0
    const angle = clamp(opts.chamferAngle || 45, 15, 75) * Math.PI / 180
    const top = normalizeNotches(w, opts.notches, "top")
    const bottom = normalizeNotches(w, opts.notches, "bottom")
    const yTop = maxDepth(w, opts.notches, "top")   // body starts below top tabs
    const x0 = s, x1 = w - s, y0 = yTop + s, y1 = yTop + h - s
    const bw = x1 - x0, bh = y1 - y0
    if (bw <= 0 || bh <= 0) return ""

    const lim = Math.min(bw, bh)
    const pts = []   // { x, y, r }
    function corner(name, cx, cy, dx, dy) {
        // dx/dy: direction from the corner into the shape (±1)
        const spec = cornerSpec(opts, name)
        const ch = clamp(spec.chamfer, 0, 0.45 * lim)
        const r = clamp(spec.radius, 0, lim / 2)
        if (ch > 0) {
            // cut length along x and y from the angle (45° → equal)
            const cx2 = ch, cy2 = clamp(ch * Math.tan(angle), 0, 0.45 * lim)
            return [{ x: cx, y: cy + dy * cy2, r: r }, { x: cx + dx * cx2, y: cy, r: r }]
        }
        return [{ x: cx, y: cy, r: r }]
    }
    // order each corner's two points along the clockwise walk
    function cw(list, flip) { return flip ? list.reverse() : list }

    // top-left → walk clockwise
    pts.push(...corner("tl", x0, y0, 1, 1))
    for (const n of top) {   // tabs sticking up out of the top edge, walking left→right
        pts.push({ x: n.x0 + s, y: y0, r: n.radius }, { x: n.x0 + s + n.slope, y: y0 - n.depth, r: n.radius },
                 { x: n.x1 - s - n.slope, y: y0 - n.depth, r: n.radius }, { x: n.x1 - s, y: y0, r: n.radius })
    }
    pts.push(...cw(corner("tr", x1, y0, -1, 1), true))
    pts.push(...corner("br", x1, y1, -1, -1))
    for (let i = bottom.length - 1; i >= 0; i--) {   // tabs hanging below the bottom edge, walking right→left
        const n = bottom[i]
        pts.push({ x: n.x1 - s, y: y1, r: n.radius }, { x: n.x1 - s - n.slope, y: y1 + n.depth, r: n.radius },
                 { x: n.x0 + s + n.slope, y: y1 + n.depth, r: n.radius }, { x: n.x0 + s, y: y1, r: n.radius })
    }
    pts.push(...cw(corner("bl", x0, y1, 1, -1), true))

    // drop duplicate consecutive points (e.g. notch flush with a corner)
    const P = pts.filter((p, i) => { const q = pts[(i + pts.length - 1) % pts.length]; return Math.abs(p.x - q.x) > 0.01 || Math.abs(p.y - q.y) > 0.01 })
    const n = P.length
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
