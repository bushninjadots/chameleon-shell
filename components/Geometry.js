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

    // top-left → walk clockwise
    pts.push(...corner("tl", tlX, y0, 1, 1))
    if (top.length > 0) {
        for (const n of top) {
            if (n.curve === "concave" && n.slope >= 2) {
                pts.push(
                    { x: xLeft + n.x0 + s, y: y0, r: 0, cubic: { c1x: xLeft + n.x0 + s + n.slope * 0.45, c1y: y0, c2x: xLeft + n.x0 + s + n.slope * 0.55, c2y: y0 - n.depth } },
                    { x: xLeft + n.x0 + s + n.slope, y: y0 - n.depth, r: 0, skipStart: true },
                    { x: xLeft + n.x1 - s - n.slope, y: y0 - n.depth, r: 0, cubic: { c1x: xLeft + n.x1 - s - n.slope * 0.55, c1y: y0 - n.depth, c2x: xLeft + n.x1 - s - n.slope * 0.45, c2y: y0 } },
                    { x: xLeft + n.x1 - s, y: y0, r: 0, skipStart: true }
                )
            } else {
                pts.push({ x: xLeft + n.x0 + s, y: y0, r: n.radius }, { x: xLeft + n.x0 + s + n.slope, y: y0 - n.depth, r: n.radius },
                         { x: xLeft + n.x1 - s - n.slope, y: y0 - n.depth, r: n.radius }, { x: xLeft + n.x1 - s, y: y0, r: n.radius })
            }
        }
    } else if (stepped) {
        pts.push({ x: scx - stepW * 0.5, y: y0, r: 0 }, { x: scx - stepW * 0.5 + stepS, y: y0 + stepD, r: 0 },
                 { x: scx + stepW * 0.5 - stepS, y: y0 + stepD, r: 0 }, { x: scx + stepW * 0.5, y: y0, r: 0 })
    }
    pts.push(...cw(corner("tr", trX, y0, -1, 1), true))
    if (rightN.length > 0) {
        for (const n of rightN) {
            const ny0 = y0 + n.x0, ny1 = y0 + n.x1
            if (n.curve === "concave" && n.slope >= 2) {
                pts.push(
                    { x: x1, y: ny0, r: 0, cubic: { c1x: x1, c1y: ny0 + n.slope * 0.45, c2x: x1 + n.depth, c2y: ny0 + n.slope * 0.55 } },
                    { x: x1 + n.depth, y: ny0 + n.slope, r: 0, skipStart: true },
                    { x: x1 + n.depth, y: ny1 - n.slope, r: 0, cubic: { c1x: x1 + n.depth, c1y: ny1 - n.slope * 0.55, c2x: x1, c2y: ny1 - n.slope * 0.45 } },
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
                pts.push(
                    { x: xLeft + n.x1 - s, y: y1, r: 0, cubic: { c1x: xLeft + n.x1 - s - n.slope * 0.45, c1y: y1, c2x: xLeft + n.x1 - s - n.slope * 0.55, c2y: y1 + n.depth } },
                    { x: xLeft + n.x1 - s - n.slope, y: y1 + n.depth, r: 0, skipStart: true },
                    { x: xLeft + n.x0 + s + n.slope, y: y1 + n.depth, r: 0, cubic: { c1x: xLeft + n.x0 + s + n.slope * 0.55, c1y: y1 + n.depth, c2x: xLeft + n.x0 + s + n.slope * 0.45, c2y: y1 } },
                    { x: xLeft + n.x0 + s, y: y1, r: 0, skipStart: true }
                )
            } else {
                pts.push({ x: xLeft + n.x1 - s, y: y1, r: n.radius }, { x: xLeft + n.x1 - s - n.slope, y: y1 + n.depth, r: n.radius },
                         { x: xLeft + n.x0 + s + n.slope, y: y1 + n.depth, r: n.radius }, { x: xLeft + n.x0 + s, y: y1, r: n.radius })
            }
        }
    } else if (stepped) {
        pts.push({ x: scx + stepW * 0.5, y: y1, r: 0 }, { x: scx + stepW * 0.5 - stepS, y: y1 - stepD, r: 0 },
                 { x: scx - stepW * 0.5 + stepS, y: y1 - stepD, r: 0 }, { x: scx - stepW * 0.5, y: y1, r: 0 })
    }
    pts.push(...cw(corner("bl", blX, y1, 1, -1), true))
    if (leftN.length > 0) {
        for (let i = leftN.length - 1; i >= 0; i--) {
            const n = leftN[i], ny0 = y0 + n.x0, ny1 = y0 + n.x1
            if (n.curve === "concave" && n.slope >= 2) {
                pts.push(
                    { x: x0, y: ny1, r: 0, cubic: { c1x: x0, c1y: ny1 - n.slope * 0.45, c2x: x0 - n.depth, c2y: ny1 - n.slope * 0.55 } },
                    { x: x0 - n.depth, y: ny1 - n.slope, r: 0, skipStart: true },
                    { x: x0 - n.depth, y: ny0 + n.slope, r: 0, cubic: { c1x: x0 - n.depth, c1y: ny0 + n.slope * 0.55, c2x: x0, c2y: ny0 + n.slope * 0.45 } },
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
        out.push({ x0: x0, x1: x1, depth: b.depth, radius: b.radius,
                   slope: clamp(b.slope, 0, Math.min(w * 0.45, (w - 12) / 2)) })
    }
    return out
}

// Miter-offset a clockwise (screen coords) polygon outward by g. Fillet radii grow on convex vertices
// and shrink on concave ones. Very sharp turns (> ~138°) are beveled instead of mitred.
function offsetPolygon(pts, g) {
    const n = pts.length
    if (!g || n < 3) return pts.map(p => Object.assign({}, p))
    const out = []
    for (let i = 0; i < n; i++) {
        const a = pts[(i + n - 1) % n], p = pts[i], b = pts[(i + 1) % n]
        const l1 = Math.hypot(p.x - a.x, p.y - a.y) || 1, l2 = Math.hypot(b.x - p.x, b.y - p.y) || 1
        const d1x = (p.x - a.x) / l1, d1y = (p.y - a.y) / l1, d2x = (b.x - p.x) / l2, d2y = (b.y - p.y) / l2
        const n1x = d1y, n1y = -d1x, n2x = d2y, n2y = -d2x          // outward normals (clockwise, y down)
        const cross = d1x * d2y - d1y * d2x
        const r0 = p.r || 0
        const r = r0 > 0 ? Math.max(0, cross >= 0 ? r0 + g : r0 - g) : 0
        const k = 1 + n1x * n2x + n1y * n2y
        if (k < 0.25) {
            out.push({ x: p.x + g * n1x, y: p.y + g * n1y, r: 0 }, { x: p.x + g * n2x, y: p.y + g * n2y, r: 0 })
        } else {
            out.push({ x: p.x + g * (n1x + n2x) / k, y: p.y + g * (n1y + n2y) / k, r: r })
        }
    }
    return out
}

// Drop repeated and collinear vertices (keeps fillet-bearing vertices).
function simplify(pts) {
    let P = pts.filter((p, i) => { const q = pts[(i + pts.length - 1) % pts.length]; return Math.hypot(p.x - q.x, p.y - q.y) > 0.01 })
    let changed = true
    while (changed && P.length > 3) {
        changed = false
        for (let i = 0; i < P.length; i++) {
            const a = P[(i + P.length - 1) % P.length], p = P[i], b = P[(i + 1) % P.length]
            if ((p.r || 0) === 0 && Math.abs((p.x - a.x) * (b.y - p.y) - (p.y - a.y) * (b.x - p.x)) < 1e-6) {
                P.splice(i, 1); changed = true; break
            }
        }
    }
    return P
}

// Inner window cutout of the unibody bezel: rectangle x0,y0 → x1,y1 with bezelCorner-style corners and
// bar bays extruded INTO the cutout from the top / bottom rim.
//   opts.radius / opts.chamfer   corner size (chamfer wins, see bezelCorner)
//   opts.grow                    offset outward into the frame (fractional ok: 0.5 crisp rim, 2.5 lip, 3.5 bevel)
//   opts.barX / opts.barW        bar box that notch `pos` is relative to
//   opts.topNotches / opts.bottomNotches   per-bar notch lists (edge field ignored)
//   opts.shoulder                fillet for bay shoulders whose own radius is 0 (default 0)
function cutoutBase(x0, y0, x1, y1, opts) {
    opts = opts || {}
    const iw = x1 - x0, ih = y1 - y0
    if (iw <= 20 || ih <= 20) return []
    const c = bezelCorner({ innerChamfer: opts.chamfer, innerRadius: opts.radius }, iw, ih)
    const bx = opts.barX || 0, bw = opts.barW || 0
    const safeL = x0 + c.reach + 2, safeR = x1 - c.reach - 2
    const shift = b => ({ x0: bx + b.x0, x1: bx + b.x1, depth: b.depth, slope: b.slope, radius: b.radius })
    // TAB islands (CHAM-27) arrive as absolute bays and are never merged with neighbours, unlike notches
    const withTabs = (bays, tabs) => bays.concat(sanitizeBays(separateTabs((tabs || []).slice().sort((a, b) => a.x0 - b.x0)
        .filter(t => !bays.some(b => t.x0 < b.x1 && t.x1 > b.x0))), safeL, safeR)).sort((a, b) => a.x0 - b.x0)
    const top = withTabs(bw > 0 ? sanitizeBays(bayList(bw, opts.topNotches).map(shift), safeL, safeR) : [], opts.topTabs)
    const bot = withTabs(bw > 0 ? sanitizeBays(bayList(bw, opts.bottomNotches).map(shift), safeL, safeR) : [], opts.bottomTabs)
    // depth budget: each side ≤ 35% of the height, and the two sides never meet (≥ 20px between them)
    const cap = ih * 0.35
    for (const b of top.concat(bot)) b.depth = Math.min(b.depth, cap)
    const dT = top.reduce((m, b) => Math.max(m, b.depth), 0), dB = bot.reduce((m, b) => Math.max(m, b.depth), 0)
    if (dT + dB > ih - 20) { const f = (ih - 20) / (dT + dB); for (const b of top.concat(bot)) b.depth *= f }
    const sh = Math.max(0, opts.shoulder || 0)
    const br = b => b.radius > 0 ? b.radius : sh
    const ch = c.chamfer, r = c.radius
    const pts = []
    if (ch > 0) pts.push({ x: x0, y: y0 + ch, r: 0 }, { x: x0 + ch, y: y0, r: 0 })
    else pts.push({ x: x0, y: y0, r: r })
    for (const b of top)
        pts.push({ x: b.x0, y: y0, r: br(b) }, { x: b.x0 + b.slope, y: y0 + b.depth, r: br(b) },
                 { x: b.x1 - b.slope, y: y0 + b.depth, r: br(b) }, { x: b.x1, y: y0, r: br(b) })
    if (ch > 0) pts.push({ x: x1 - ch, y: y0, r: 0 }, { x: x1, y: y0 + ch, r: 0 }, { x: x1, y: y1 - ch, r: 0 }, { x: x1 - ch, y: y1, r: 0 })
    else pts.push({ x: x1, y: y0, r: r }, { x: x1, y: y1, r: r })
    for (let i = bot.length - 1; i >= 0; i--) {
        const b = bot[i]
        pts.push({ x: b.x1, y: y1, r: br(b) }, { x: b.x1 - b.slope, y: y1 - b.depth, r: br(b) },
                 { x: b.x0 + b.slope, y: y1 - b.depth, r: br(b) }, { x: b.x0, y: y1, r: br(b) })
    }
    if (ch > 0) pts.push({ x: x0 + ch, y: y1, r: 0 }, { x: x0, y: y1 - ch, r: 0 })
    else pts.push({ x: x0, y: y1, r: r })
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
    var w = (borderMode === "double-bevel" ? Math.max(1.5, borderSize) : borderSize) + 2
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
function bezelFinish(cfg, bar) {
    cfg = cfg || {}; bar = bar || {}
    const pick = k => cfg[k] !== undefined && cfg[k] !== "" ? cfg[k] : bar[k]
    const border = pick("border") || "hairline"
    const op = Number(pick("opacity"))
    return {
        fill: pick("fill") || "solid",
        opacity: isFinite(op) && pick("opacity") !== undefined ? clamp(op, 0, 1) : 1,
        border: ["hairline", "double-bevel", "accent", "glow", "none"].indexOf(border) !== -1 ? border : "hairline",
        borderColor: pick("borderColor") || "",
        accent: pick("accent") || ""
    }
}

// island morph: the neck that joins a bar island (x1..x2 at y 0) to the popup growing out of it (its edge at y h).
// Straight sides that flare into concave shoulders of radius r (clamped to h and half the neck), so island, neck
// and panel read as one surface. overlap extends the fill past the panel edge to hide its border under the mouth.
// stroke = the two side lines only (no top or bottom edge). Draw it flipped for popups that open upwards.
function neckPath(x1, x2, h, r, overlap) {
    const rr = Math.max(0, Math.min(r, h, (x2 - x1) / 2)), ov = Math.max(0, overlap || 0)
    const n = v => Math.round(v * 100) / 100
    const yb = n(h - rr)
    const fill = "M " + n(x1) + " 0 L " + n(x2) + " 0 L " + n(x2) + " " + yb + " Q " + n(x2) + " " + n(h) + " " + n(x2 + rr) + " " + n(h)
        + (ov > 0 ? " L " + n(x2 + rr) + " " + n(h + ov) + " L " + n(x1 - rr) + " " + n(h + ov) : "")
        + " L " + n(x1 - rr) + " " + n(h) + " Q " + n(x1) + " " + n(h) + " " + n(x1) + " " + yb + " Z"
    const stroke = "M " + n(x2) + " 0 L " + n(x2) + " " + yb + " Q " + n(x2) + " " + n(h) + " " + n(x2 + rr) + " " + n(h)
        + " M " + n(x1) + " 0 L " + n(x1) + " " + yb + " Q " + n(x1) + " " + n(h) + " " + n(x1 - rr) + " " + n(h)
    return { fill: fill, stroke: stroke }
}
