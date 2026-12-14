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
    if (base === "left" || base === "right") return base
    if (!invert) return base
    return base === "bottom" ? "top" : "bottom"
}

// Merge notches whose inner gap is ≤ 16px into one bay; resolve pos to px centers along span (w or h).
function normalizeNotches(span, list, edge, invert) {
    const ns = (list || []).filter(n => flipEdge(n.edge, invert) === edge && n.width > 0 && n.depth > 0).map(n => {
        const cx = n.pos > 1 ? n.pos : n.pos * span
        const half = n.width / 2
        return { x0: clamp(cx - half, 0, span), x1: clamp(cx + half, 0, span), depth: n.depth,
                 slope: n.slope !== undefined ? n.slope : n.depth, radius: n.radius || 0, curve: n.curve || "" }
    }).sort((a, b) => a.x0 - b.x0)
    const out = []
    for (const n of ns) {
        const last = out[out.length - 1]
        if (last && n.x0 - last.x1 <= 16) {
            last.x1 = Math.max(last.x1, n.x1)
            last.depth = Math.max(last.depth, n.depth)
            last.slope = Math.max(last.slope, n.slope)
            last.radius = Math.max(last.radius, n.radius)
            last.curve = last.curve || n.curve
        } else out.push(Object.assign({}, n))
    }
    for (const n of out) n.slope = clamp(n.slope, 0, (n.x1 - n.x0) * 0.45)
    return out
}

function maxDepth(span, notches, edge, invert) {
    return normalizeNotches(span, notches, edge, invert).reduce((m, n) => Math.max(m, n.depth), 0)
}

function concaveRun(n) {
    return clamp(Math.max(n.slope, Math.min(n.radius || 0, n.depth * 2.2)), n.slope, (n.x1 - n.x0) * 0.45)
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
    const leftN = normalizeNotches(h, opts.notches, "left", false)
    const rightN = normalizeNotches(h, opts.notches, "right", false)
    const yTop = maxDepth(w, opts.notches, "top", invert)
    const xLeft = maxDepth(h, opts.notches, "left", false)
    const x0 = xLeft + s, x1 = xLeft + w - s, y0 = yTop + s, y1 = yTop + h - s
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
    const stepW = stepWidth(bw)
    const stepD = Math.min(4, Math.max(2, bh * 0.10))
    const stepS = stepD
    const scx = (x0 + x1) * 0.5

    // Optional reactive trapezoid cavity cut inward from the screen-facing edge around a center floating pill
    const co = (opts.cutout && opts.cutout.w > 0 && opts.cutout.h > 0) ? opts.cutout : null
    const coGap = co && co.gap !== undefined ? Number(co.gap) : 10
    const coDepthFrac = co && co.depthFrac !== undefined ? Number(co.depthFrac) : 0.92
    const coSlant = co && co.slant !== undefined ? Number(co.slant) : 0.9
    const coNd = co ? clamp(Math.min(bh * coDepthFrac, Number(co.h) + 6), 0, Math.max(0, bh - 2.5)) : 0
    const tlSpec = cornerSpec(opts, "tl"), trSpec = cornerSpec(opts, "tr")
    const brSpec = cornerSpec(opts, "br"), blSpec = cornerSpec(opts, "bl")
    const coMarginL = Math.max(tlSpec.chamfer, tlSpec.radius, blSpec.chamfer, blSpec.radius)
    const coMarginR = Math.max(trSpec.chamfer, trSpec.radius, brSpec.chamfer, brSpec.radius)
    const coAvail = Math.max(0, bw - coMarginL - coMarginR - 12)
    const coSl = co ? clamp(coNd * coSlant, 0, coAvail * 0.25) : 0
    const coNw = co ? clamp(Number(co.w) + coGap * 2, 0, Math.max(0, coAvail - coSl * 2)) : 0
    const coRadius = co && co.radius !== undefined ? clamp(Number(co.radius) || 0, 0, Math.min(coNd * 0.45, coNw * 0.25)) : 0
    const coLo = x0 + coMarginL + coNw * 0.5 + coSl + 4
    const coHi = x1 - coMarginR - coNw * 0.5 - coSl - 4
    const coCx = (co && coLo <= coHi) ? clamp(xLeft + (co.cx !== undefined ? Number(co.cx) : w * 0.5), coLo, coHi) : (x0 + x1) * 0.5
    const drawCutout = Boolean(co && coLo <= coHi && coNd > 0.5 && coNw > 4)

    // top-left → walk clockwise
    pts.push(...corner("tl", tlX, y0, 1, 1))
    if (top.length > 0) {
        for (const n of top) {
            if (n.curve === "concave" && n.slope >= 2) {
                const run = concaveRun(n)
                pts.push(
                    { x: xLeft + n.x0 + s, y: y0, r: 0, cubic: { c1x: xLeft + n.x0 + s + run * 0.5, c1y: y0, c2x: xLeft + n.x0 + s + run * 0.5, c2y: y0 - n.depth } },
                    { x: xLeft + n.x0 + s + run, y: y0 - n.depth, r: 0, skipStart: true },
                    { x: xLeft + n.x1 - s - run, y: y0 - n.depth, r: 0, cubic: { c1x: xLeft + n.x1 - s - run * 0.5, c1y: y0 - n.depth, c2x: xLeft + n.x1 - s - run * 0.5, c2y: y0 } },
                    { x: xLeft + n.x1 - s, y: y0, r: 0, skipStart: true }
                )
            } else {
                pts.push({ x: xLeft + n.x0 + s, y: y0, r: n.radius }, { x: xLeft + n.x0 + s + n.slope, y: y0 - n.depth, r: n.radius },
                         { x: xLeft + n.x1 - s - n.slope, y: y0 - n.depth, r: n.radius }, { x: xLeft + n.x1 - s, y: y0, r: n.radius })
            }
        }
    } else if (drawCutout && !invert) {
        pts.push({ x: coCx - coNw * 0.5 - coSl, y: y0, r: coRadius },
                 { x: coCx - coNw * 0.5, y: y0 + coNd, r: coRadius },
                 { x: coCx + coNw * 0.5, y: y0 + coNd, r: coRadius },
                 { x: coCx + coNw * 0.5 + coSl, y: y0, r: coRadius })
    } else if (stepped) {
        pts.push({ x: scx - stepW * 0.5, y: y0, r: 0 }, { x: scx - stepW * 0.5 + stepS, y: y0 + stepD, r: 0 },
                 { x: scx + stepW * 0.5 - stepS, y: y0 + stepD, r: 0 }, { x: scx + stepW * 0.5, y: y0, r: 0 })
    }
    pts.push(...cw(corner("tr", trX, y0, -1, 1), true))
    if (rightN.length > 0) {
        for (const n of rightN) {
            const ny0 = y0 + n.x0, ny1 = y0 + n.x1
            if (n.curve === "concave" && n.slope >= 2) {
                const run = concaveRun(n)
                pts.push(
                    { x: x1, y: ny0, r: 0, cubic: { c1x: x1, c1y: ny0 + run * 0.5, c2x: x1 + n.depth, c2y: ny0 + run * 0.5 } },
                    { x: x1 + n.depth, y: ny0 + run, r: 0, skipStart: true },
                    { x: x1 + n.depth, y: ny1 - run, r: 0, cubic: { c1x: x1 + n.depth, c1y: ny1 - run * 0.5, c2x: x1, c2y: ny1 - run * 0.5 } },
                    { x: x1, y: ny1, r: 0, skipStart: true }
                )
            } else {
                pts.push({ x: x1, y: ny0, r: n.radius }, { x: x1 + n.depth, y: ny0 + n.slope, r: n.radius },
                         { x: x1 + n.depth, y: ny1 - n.slope, r: n.radius }, { x: x1, y: ny1, r: n.radius })
            }
        }
    }
    pts.push(...corner("br", brX, y1, -1, -1))
    if (bottom.length > 0) {
        for (let i = bottom.length - 1; i >= 0; i--) {
            const n = bottom[i]
            if (n.curve === "concave" && n.slope >= 2) {
                const run = concaveRun(n)
                pts.push(
                    { x: xLeft + n.x1 - s, y: y1, r: 0, cubic: { c1x: xLeft + n.x1 - s - run * 0.5, c1y: y1, c2x: xLeft + n.x1 - s - run * 0.5, c2y: y1 + n.depth } },
                    { x: xLeft + n.x1 - s - run, y: y1 + n.depth, r: 0, skipStart: true },
                    { x: xLeft + n.x0 + s + run, y: y1 + n.depth, r: 0, cubic: { c1x: xLeft + n.x0 + s + run * 0.5, c1y: y1 + n.depth, c2x: xLeft + n.x0 + s + run * 0.5, c2y: y1 } },
                    { x: xLeft + n.x0 + s, y: y1, r: 0, skipStart: true }
                )
            } else {
                pts.push({ x: xLeft + n.x1 - s, y: y1, r: n.radius }, { x: xLeft + n.x1 - s - n.slope, y: y1 + n.depth, r: n.radius },
                         { x: xLeft + n.x0 + s + n.slope, y: y1 + n.depth, r: n.radius }, { x: xLeft + n.x0 + s, y: y1, r: n.radius })
            }
        }
    } else if (drawCutout && invert) {
        pts.push({ x: coCx + coNw * 0.5 + coSl, y: y1, r: coRadius },
                 { x: coCx + coNw * 0.5, y: y1 - coNd, r: coRadius },
                 { x: coCx - coNw * 0.5, y: y1 - coNd, r: coRadius },
                 { x: coCx - coNw * 0.5 - coSl, y: y1, r: coRadius })
    } else if (stepped) {
        pts.push({ x: scx + stepW * 0.5, y: y1, r: 0 }, { x: scx + stepW * 0.5 - stepS, y: y1 - stepD, r: 0 },
                 { x: scx - stepW * 0.5 + stepS, y: y1 - stepD, r: 0 }, { x: scx - stepW * 0.5, y: y1, r: 0 })
    }
    pts.push(...cw(corner("bl", blX, y1, 1, -1), true))
    if (leftN.length > 0) {
        for (let i = leftN.length - 1; i >= 0; i--) {
            const n = leftN[i], ny0 = y0 + n.x0, ny1 = y0 + n.x1
            if (n.curve === "concave" && n.slope >= 2) {
                const run = concaveRun(n)
                pts.push(
                    { x: x0, y: ny1, r: 0, cubic: { c1x: x0, c1y: ny1 - run * 0.5, c2x: x0 - n.depth, c2y: ny1 - run * 0.5 } },
                    { x: x0 - n.depth, y: ny1 - run, r: 0, skipStart: true },
                    { x: x0 - n.depth, y: ny0 + run, r: 0, cubic: { c1x: x0 - n.depth, c1y: ny0 + run * 0.5, c2x: x0, c2y: ny0 + run * 0.5 } },
                    { x: x0, y: ny0, r: 0, skipStart: true }
                )
            } else {
                pts.push({ x: x0, y: ny1, r: n.radius }, { x: x0 - n.depth, y: ny1 - n.slope, r: n.radius },
                         { x: x0 - n.depth, y: ny0 + n.slope, r: n.radius }, { x: x0, y: ny0, r: n.radius })
            }
        }
    }

    return filleted(pts)
}

// Emit a closed path through vertices { x, y, r } with quadratic fillets or cubic S-curve shoulders.
function filleted(pts) {
    const P = pts.filter((p, i) => { const q = pts[(i + pts.length - 1) % pts.length]; return Math.abs(p.x - q.x) > 0.01 || Math.abs(p.y - q.y) > 0.01 })
    const n = P.length
    if (n < 3) return ""
    const f = v => Math.round(v * 100) / 100
    let d = ""
    for (let i = 0; i < n; i++) {
        const p = P[i], a = P[(i + n - 1) % n], b = P[(i + 1) % n]
        if (p.cubic) {
            d += (p.skipStart ? "" : (i === 0 ? "M " : " L ") + f(p.x) + " " + f(p.y))
                + " C " + f(p.cubic.c1x) + " " + f(p.cubic.c1y) + " " + f(p.cubic.c2x) + " " + f(p.cubic.c2y) + " " + f(b.x) + " " + f(b.y)
            continue
        }
        if (p.skipStart) continue
        const la = Math.hypot(p.x - a.x, p.y - a.y), lb = Math.hypot(b.x - p.x, b.y - p.y)
        const r = Math.min(p.r || 0, la / 2, lb / 2)
        if (r < 0.5) { d += (i === 0 ? "M " : " L ") + f(p.x) + " " + f(p.y); continue }
        const ax = p.x + (a.x - p.x) * r / la, ay = p.y + (a.y - p.y) * r / la
        const bx = p.x + (b.x - p.x) * r / lb, by = p.y + (b.y - p.y) * r / lb
        d += (i === 0 ? "M " : " L ") + f(ax) + " " + f(ay) + " Q " + f(p.x) + " " + f(p.y) + " " + f(bx) + " " + f(by)
    }
    return d + " Z"
}

// ── Unibody bezel engine (CHAM-24/25) ────────────────────────────────────────────────────────────
// Corner precedence: chamfer > 0 → "cut" (radius ignored); else radius > 0 → "round"; else "square".
// lim = min(iw, ih) * 0.2, and both sizes are capped at 28px. reach = how far the corner eats into each edge.
function bezelCorner(cfg, iw, ih) {
    cfg = cfg || {}
    const lim = Math.max(0, Math.min(28, Math.min(iw, ih) * 0.2))
    const ch = clamp(Number(cfg.innerChamfer) || 0, 0, lim)
    const r = ch > 0 ? 0 : clamp(Number(cfg.innerRadius) || 0, 0, lim)
    return { style: ch > 0 ? "cut" : r > 0 ? "round" : "square", chamfer: ch, radius: r, reach: ch > 0 ? ch : r }
}

// Edge-agnostic notch list → px spans relative to the bar box. The list is per bar, so a bottom bar's
// notches are accepted whether they are authored edge "top" (layout.json) or canonical "bottom" (ShellState).
function bayList(w, list) {
    return normalizeNotches(w, (list || []).map(n => Object.assign({}, n, { edge: "bottom" })), "bottom", false)
}

// FR-08: neighbouring tabs that touch or overlap (the strip reports each 6px past its island, the default island gap is
// 8px) are split at the midpoint with a 2px gap, so their shoulders never cross (a crossing made a hole in the plate)
function separateTabs(tabs) {
    const out = tabs.map(t => Object.assign({}, t))
    for (let i = 1; i < out.length; i++) {
        const a = out[i - 1], b = out[i]
        if (b.x0 < a.x1 + 2) { const mid = (a.x1 + b.x0) / 2; a.x1 = mid - 1; b.x0 = mid + 1 }
    }
    return out
}

// FR-11: the stepped border's centre recess is a detail: ≤ 160px even on a 1900px bar
function stepWidth(bw) { return Math.min(160, bw * 0.42, Math.max(36, bw * 0.28)) }

// Clip bays clear of the corner reach, drop ones too narrow to draw, keep a ≥ 12px flat floor.
function sanitizeBays(bays, safeL, safeR) {
    const out = []
    for (const b of bays) {
        const x0 = Math.max(b.x0, safeL), x1 = Math.min(b.x1, safeR), w = x1 - x0
        if (w < 16) continue
        out.push({ x0: x0, x1: x1, depth: b.depth, radius: b.radius, curve: b.curve || "",
                   slope: clamp(b.slope, 0, Math.min(w * 0.45, (w - 12) / 2)) })
    }
    return out
}

// Miter-offset a clockwise (screen coords) polygon outward by g. Fillet radii grow on convex vertices
// and shrink on concave ones. Preserves cubic S-curve bay descriptors; sharp turns (> ~138°) bevel instead.
function offsetPolygon(pts, g) {
    const n = pts.length
    if (!g || n < 3) return pts.map(p => Object.assign({}, p))
    const shift = (ax, ay, bx, by) => {
        const l = Math.hypot(bx - ax, by - ay) || 1
        return { x: g * (by - ay) / l, y: g * -(bx - ax) / l }
    }
    const base = pts.map((p, i) => {
        const a = pts[(i + n - 1) % n], b = pts[(i + 1) % n]
        const n1 = shift(a.x, a.y, p.x, p.y), n2 = shift(p.x, p.y, b.x, b.y)
        const cross = (p.x - a.x) * (b.y - p.y) - (p.y - a.y) * (b.x - p.x)
        const r0 = p.r || 0, r = r0 > 0 ? Math.max(0, cross >= 0 ? r0 + g : r0 - g) : 0
        const k = 1 + (n1.x * n2.x + n1.y * n2.y) / (g * g)
        const out = k < 0.25 ? [{ x: p.x + n1.x, y: p.y + n1.y, r: 0 }, { x: p.x + n2.x, y: p.y + n2.y, r: 0 }]
                             : [{ x: p.x + (n1.x + n2.x) / k, y: p.y + (n1.y + n2.y) / k, r: r }]
        if (p.cubic) {
            out[out.length - 1].cubic = { c1x: p.cubic.c1x + n2.x, c1y: p.cubic.c1y + n2.y, c2x: p.cubic.c2x + n2.x, c2y: p.cubic.c2y + n2.y }
        }
        if (p.skipStart) out[0].skipStart = true
        return out
    })
    return [].concat(...base)
}

// Drop repeated and collinear vertices (keeps fillet-bearing and cubic vertices).
function simplify(pts) {
    let P = pts.filter((p, i) => { const q = pts[(i + pts.length - 1) % pts.length]; return p.cubic || p.skipStart || Math.hypot(p.x - q.x, p.y - q.y) > 0.01 })
    let changed = true
    while (changed && P.length > 3) {
        changed = false
        for (let i = 0; i < P.length; i++) {
            const a = P[(i + P.length - 1) % P.length], p = P[i], b = P[(i + 1) % P.length]
            if (!p.cubic && !p.skipStart && !a.cubic && !b.cubic && (p.r || 0) === 0
                    && Math.abs((p.x - a.x) * (b.y - p.y) - (p.y - a.y) * (b.x - p.x)) < 1e-6) {
                P.splice(i, 1); changed = true; break
            }
        }
    }
    return P
}

function _cutoutBay(edge, b, ec, r) {
    const conc = b.curve === "concave" && b.slope >= 2
    if (edge === "top") {
        if (!conc) return [{ x: b.x0, y: ec, r: r }, { x: b.x0 + b.slope, y: ec + b.depth, r: r },
                           { x: b.x1 - b.slope, y: ec + b.depth, r: r }, { x: b.x1, y: ec, r: r }]
        return [{ x: b.x0, y: ec, r: 0, cubic: { c1x: b.x0 + b.slope * 0.45, c1y: ec, c2x: b.x0 + b.slope * 0.55, c2y: ec + b.depth } },
                { x: b.x0 + b.slope, y: ec + b.depth, r: 0, skipStart: true },
                { x: b.x1 - b.slope, y: ec + b.depth, r: 0, cubic: { c1x: b.x1 - b.slope * 0.55, c1y: ec + b.depth, c2x: b.x1 - b.slope * 0.45, c2y: ec } },
                { x: b.x1, y: ec, r: 0, skipStart: true }]
    }
    if (edge === "bottom") {
        if (!conc) return [{ x: b.x1, y: ec, r: r }, { x: b.x1 - b.slope, y: ec - b.depth, r: r },
                           { x: b.x0 + b.slope, y: ec - b.depth, r: r }, { x: b.x0, y: ec, r: r }]
        return [{ x: b.x1, y: ec, r: 0, cubic: { c1x: b.x1 - b.slope * 0.45, c1y: ec, c2x: b.x1 - b.slope * 0.55, c2y: ec - b.depth } },
                { x: b.x1 - b.slope, y: ec - b.depth, r: 0, skipStart: true },
                { x: b.x0 + b.slope, y: ec - b.depth, r: 0, cubic: { c1x: b.x0 + b.slope * 0.55, c1y: ec - b.depth, c2x: b.x0 + b.slope * 0.45, c2y: ec } },
                { x: b.x0, y: ec, r: 0, skipStart: true }]
    }
    if (edge === "right") {
        if (!conc) return [{ x: ec, y: b.x0, r: r }, { x: ec - b.depth, y: b.x0 + b.slope, r: r },
                           { x: ec - b.depth, y: b.x1 - b.slope, r: r }, { x: ec, y: b.x1, r: r }]
        return [{ x: ec, y: b.x0, r: 0, cubic: { c1x: ec, c1y: b.x0 + b.slope * 0.45, c2x: ec - b.depth, c2y: b.x0 + b.slope * 0.55 } },
                { x: ec - b.depth, y: b.x0 + b.slope, r: 0, skipStart: true },
                { x: ec - b.depth, y: b.x1 - b.slope, r: 0, cubic: { c1x: ec - b.depth, c1y: b.x1 - b.slope * 0.55, c2x: ec, c2y: b.x1 - b.slope * 0.45 } },
                { x: ec, y: b.x1, r: 0, skipStart: true }]
    }
    if (!conc) return [{ x: ec, y: b.x1, r: r }, { x: ec + b.depth, y: b.x1 - b.slope, r: r },
                       { x: ec + b.depth, y: b.x0 + b.slope, r: r }, { x: ec, y: b.x0, r: r }]
    return [{ x: ec, y: b.x1, r: 0, cubic: { c1x: ec, c1y: b.x1 - b.slope * 0.45, c2x: ec + b.depth, c2y: b.x1 - b.slope * 0.55 } },
            { x: ec + b.depth, y: b.x1 - b.slope, r: 0, skipStart: true },
            { x: ec + b.depth, y: b.x0 + b.slope, r: 0, cubic: { c1x: ec + b.depth, c1y: b.x0 + b.slope * 0.55, c2x: ec, c2y: b.x0 + b.slope * 0.45 } },
            { x: ec, y: b.x0, r: 0, skipStart: true }]
}

// Inner window cutout of the unibody bezel with top/bottom/left/right bar bays extruded into the cutout rim.
function cutoutBase(x0, y0, x1, y1, opts) {
    opts = opts || {}
    const iw = x1 - x0, ih = y1 - y0
    if (iw <= 20 || ih <= 20) return []
    const c = bezelCorner({ innerChamfer: opts.chamfer, innerRadius: opts.radius }, iw, ih)
    const bx = opts.barX || 0, bw = opts.barW || 0
    const ry = opts.railY !== undefined ? opts.railY : y0, rh = opts.railH !== undefined ? opts.railH : ih
    const safeL = x0 + c.reach + 2, safeR = x1 - c.reach - 2, safeT = y0 + c.reach + 2, safeB = y1 - c.reach - 2
    const shiftX = b => ({ x0: bx + b.x0, x1: bx + b.x1, depth: b.depth, slope: b.slope, radius: b.radius, curve: b.curve || "" })
    const shiftY = b => ({ x0: ry + b.x0, x1: ry + b.x1, depth: b.depth, slope: b.slope, radius: b.radius, curve: b.curve || "" })
    const withTabs = (bays, tabs) => bays.concat(sanitizeBays(separateTabs((tabs || []).slice().sort((a, b) => a.x0 - b.x0)
        .filter(t => !bays.some(b => t.x0 < b.x1 && t.x1 > b.x0))), safeL, safeR)).sort((a, b) => a.x0 - b.x0)
    const top = withTabs(bw > 0 ? sanitizeBays(bayList(bw, opts.topNotches).map(shiftX), safeL, safeR) : [], opts.topTabs)
    const bot = withTabs(bw > 0 ? sanitizeBays(bayList(bw, opts.bottomNotches).map(shiftX), safeL, safeR) : [], opts.bottomTabs)
    const leftB = rh > 0 && opts.leftNotches ? sanitizeBays(bayList(rh, opts.leftNotches).map(shiftY), safeT, safeB) : []
    const rightB = rh > 0 && opts.rightNotches ? sanitizeBays(bayList(rh, opts.rightNotches).map(shiftY), safeT, safeB) : []
    const capH = ih * 0.35, capW = iw * 0.35
    for (const b of top.concat(bot)) b.depth = Math.min(b.depth, capH)
    for (const b of leftB.concat(rightB)) b.depth = Math.min(b.depth, capW)
    const dT = top.reduce((m, b) => Math.max(m, b.depth), 0), dB = bot.reduce((m, b) => Math.max(m, b.depth), 0)
    if (dT + dB > ih - 20) { const f = (ih - 20) / (dT + dB); for (const b of top.concat(bot)) b.depth *= f }
    const dL = leftB.reduce((m, b) => Math.max(m, b.depth), 0), dR = rightB.reduce((m, b) => Math.max(m, b.depth), 0)
    if (dL + dR > iw - 20) { const f = (iw - 20) / (dL + dR); for (const b of leftB.concat(rightB)) b.depth *= f }
    const sh = Math.max(0, opts.shoulder || 0), br = b => b.radius > 0 ? b.radius : sh, ch = c.chamfer, r = c.radius
    const pts = ch > 0 ? [{ x: x0, y: y0 + ch, r: 0 }, { x: x0 + ch, y: y0, r: 0 }] : [{ x: x0, y: y0, r: r }]
    for (const b of top) pts.push(..._cutoutBay("top", b, y0, br(b)))
    if (ch > 0) pts.push({ x: x1 - ch, y: y0, r: 0 }, { x: x1, y: y0 + ch, r: 0 })
    else pts.push({ x: x1, y: y0, r: r })
    for (const b of rightB) pts.push(..._cutoutBay("right", b, x1, br(b)))
    if (ch > 0) pts.push({ x: x1, y: y1 - ch, r: 0 }, { x: x1 - ch, y: y1, r: 0 })
    else pts.push({ x: x1, y: y1, r: r })
    for (let i = bot.length - 1; i >= 0; i--) pts.push(..._cutoutBay("bottom", bot[i], y1, br(bot[i])))
    if (ch > 0) pts.push({ x: x0 + ch, y: y1, r: 0 }, { x: x0, y: y1 - ch, r: 0 })
    else pts.push({ x: x0, y: y1, r: r })
    for (let i = leftB.length - 1; i >= 0; i--) pts.push(..._cutoutBay("left", leftB[i], x0, br(leftB[i])))
    return simplify(pts)
}

function cutoutPath(x0, y0, x1, y1, opts) {
    const base = cutoutBase(x0, y0, x1, y1, opts)
    if (base.length < 3) return ""
    return filleted(simplify(offsetPolygon(base, (opts && opts.grow) || 0)))
}

// Centered tick grid over [a, b]: even count so the span center is always a tick (and always major).
function tickGrid(a, b, pitch, majorEvery) {
    if (!(b > a) || pitch <= 0) return []
    const n = 2 * Math.floor((b - a) / pitch / 2), start = (a + b) / 2 - n * pitch / 2, out = []
    for (let k = 0; k <= n; k++)
        out.push({ pos: Math.round(start + k * pitch), major: majorEvery > 0 && (k - n / 2) % majorEvery === 0 })
    return out
}


// Horizontal strip ticks hanging down from y (the rim row above it). skip: [[x0, x1], …] intervals to avoid.
function stripTicks(a, b, y, pitch, majorEvery, minor, major, skip) {
    const f = v => Math.round(v * 100) / 100
    let d = ""
    for (const t of tickGrid(a, b, pitch, majorEvery)) {
        if ((skip || []).some(s => t.pos >= s[0] && t.pos <= s[1])) continue
        const len = t.major && major > 0 ? major : minor
        d += "M " + f(t.pos + 0.5) + " " + f(y) + " V " + f(y + len) + " "
    }
    return d.trim()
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

// Two-tone hairline (inspiration brief #2; audit V-07 / WF-19): thin light borders get a dark keyline 1px past each
// side, drawn under the line, so the edge reads on cream wallpapers as well as dark ones (on dark ones it vanishes).
// Coloured / decorative borders (accent, glow, stepped, brackets) and the selected signal line already carry contrast.
function keyline(borderMode, borderSize, selected) {
    if (selected || !(borderSize > 0) || (borderMode !== "hairline" && borderMode !== "double-bevel")) return { width: 0, alpha: 0 }
    var w = borderSize + 1   // half a pixel of dark edge each side: holds on light wallpaper without reading as a thick border
    return { width: w, alpha: 0.55 }
}

// FR-12: the border a floating panel (HudFrame: launcher, notifications, toasts) draws for the preset's bar border, so
// every popup speaks one language with Bento / SYS.CFG: bevel stays bevel, brackets get a hairline chassis (HudFrame adds
// the brackets), coloured lines pass through, stepped never dents a panel
function panelBorder(barBorder) {
    if (barBorder === "double-bevel" || barBorder === "dashed" || barBorder === "glow" || barBorder === "accent") return barBorder
    return "hairline"
}

// FR-01: the bezel plate's finish. A fused/tabbed bar has no chassis of its own, so the plate wears the bar's fill,
// opacity and border; the bezel block's own keys win. Island-only borders (brackets, stepped, dashed) become a rim.
function bezelFinish(cfg, bar, shell) {
    cfg = cfg || {}; bar = bar || {}
    const pick = k => cfg[k] !== undefined && cfg[k] !== "" ? cfg[k] : bar[k]
    const border = pick("border") || "hairline"
    const op = Number(pick("opacity"))
    const width = Number(cfg.borderWidth !== undefined ? cfg.borderWidth : (bar.borderSize ?? 1))
    const colorMode = cfg.borderColorMode || (cfg.borderColor ? "override" : "shell")
    const shellAccent = shell && (shell.border === "accent" || shell.border === "glow")
    const shellColor = shell && (shell.borderColor || (shellAccent ? shell.accent || "decor" : "hairline"))
    const legacyColor = cfg.borderColor || bar.borderColor || ""
    const customColor = cfg.borderCustomColor || cfg.borderColor
    const rgb = /^#[0-9a-f]{6}$/i
    const borderColor = colorMode === "theme" ? cfg.borderThemeColor || (cfg.borderColor && !rgb.test(cfg.borderColor) ? cfg.borderColor : "hairline")
        : colorMode === "custom" ? (rgb.test(customColor) ? customColor : shellColor || "hairline")
        : colorMode === "shell" ? shellColor || legacyColor : legacyColor
    return {
        fill: pick("fill") || "solid",
        opacity: isFinite(op) && pick("opacity") !== undefined ? clamp(op, 0, 1) : 1,
        border: ["hairline", "double-bevel", "accent", "glow", "none"].indexOf(border) !== -1 ? border : "hairline",
        borderColor,
        borderWidth: isFinite(width) ? clamp(width, 1, 4) : 1,
        fillColor: cfg.fillColor || "",
        accent: pick("accent") || ""
    }
}

