.pragma library

// FrameRoom — where widgets that grow out of the screen frame find room round the windows, and how they travel there
// (modules/widgets/frame/FramePanels.qml). No state and no Qt; tools/frame-room-check.mjs tests this file.
// A spot: { edge: "top" | "right" | "bottom" | "left", at: its middle along that edge, px on screen, w, h, shape }.
// "opening" is the frame's opening [x0, y0, x1, y1]. Items come most important first.

var WINDOW_GAP = 14          // px between a widget and a window
var PANEL_GAP = 26           // between two widgets: the frame's line shows between them
var RADIUS = 18              // rounding of their corners, as Geometry.filleted takes it
var EDGES = ["top", "right", "bottom", "left"]

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }
function flat(edge) { return edge === "top" || edge === "bottom" }
function long(spot) { return flat(spot.edge) ? spot.w : spot.h }
function deep(spot) { return flat(spot.edge) ? spot.h : spot.w }

// the screen rectangle of a spot that reaches "d" px into the opening (all of it when left out)
function rect(o, spot, d) {
    var l = long(spot), k = d === undefined ? deep(spot) : d, a = spot.at - l / 2
    return spot.edge === "top" ? { x: a, y: o[1], w: l, h: k } : spot.edge === "bottom" ? { x: a, y: o[3] - k, w: l, h: k }
        : spot.edge === "left" ? { x: o[0], y: a, w: k, h: l } : { x: o[2] - k, y: a, w: k, h: l }
}
function hits(a, b, gap) {
    return a.x < b.x + b.w + gap && b.x < a.x + a.w + gap && a.y < b.y + b.h + gap && b.y < a.y + a.h + gap
}
function middle(r) { return { x: r.x + r.w / 2, y: r.y + r.h / 2 } }

// the edge a rectangle on the desktop belongs to: the nearest one its shape may hang from
function homeEdge(o, r, edges) {
    var off = { left: r.x - o[0], right: o[2] - r.x - r.w, top: r.y - o[1], bottom: o[3] - r.y - r.h }, best = edges[0]
    edges.forEach(function (e) { if (off[e] < off[best]) best = e })
    return best
}

// the free middle nearest to "want" for one shape on one edge, or null
function nearestFree(o, edge, shape, want, blocks, margin) {
    var isFlat = flat(edge), len = isFlat ? shape.w : shape.h, dep = isFlat ? shape.h : shape.w
    var lo = (isFlat ? o[0] : o[1]) + margin + len / 2, hi = (isFlat ? o[2] : o[3]) - margin - len / 2
    if (lo > hi || dep > (isFlat ? o[3] - o[1] : o[2] - o[0]) * 0.62) return null
    var strip = rect(o, { edge: edge, at: 0, w: isFlat ? 0 : dep, h: isFlat ? dep : 0 }), bans = []
    blocks.forEach(function (b) {
        var r = b.r
        if (isFlat ? r.y >= strip.y + strip.h + b.gap || r.y + r.h + b.gap <= strip.y : r.x >= strip.x + strip.w + b.gap || r.x + r.w + b.gap <= strip.x) return
        bans.push(isFlat ? [r.x - b.gap - len / 2, r.x + r.w + b.gap + len / 2] : [r.y - b.gap - len / 2, r.y + r.h + b.gap + len / 2])
    })
    bans.sort(function (a, b) { return a[0] - b[0] })
    var best = null, from = lo
    var offer = function (a, b) {
        if (a > b) return
        var p = clamp(want, a, b)
        if (best === null || Math.abs(p - want) < Math.abs(best - want)) best = p
    }
    bans.forEach(function (b) { offer(from, Math.min(hi, b[0])); from = Math.max(from, b[1]) })
    offer(from, hi)
    return best
}
function free(o, spot, blocks, margin) {
    var p = nearestFree(o, spot.edge, spot, spot.at, blocks, margin)
    return p !== null && Math.abs(p - spot.at) < 0.5
}

function _spot(edge, at, shape, index) { return { edge: edge, at: at, w: shape.w, h: shape.h, style: shape.style, shape: index } }

// how far down the list a shape is; two that are as good as each other share a tier
function tier(shape, index) { return shape.tier === undefined ? index : shape.tier }

// the best place for one item: a roomier shape beats a nearer place; where it stands now beats a move that wins nothing
function _best(o, item, from, was, blocks, margin) {
    var best = null, cost = Infinity, heart = middle(rect(o, from))
    if (was && !was.folded) {
        var i = item.shapes.findIndex(function (s) { return s.w === was.w && s.h === was.h && s.style === was.style && s.edges.indexOf(was.edge) >= 0 })
        if (i >= 0 && free(o, was, blocks, margin)) { best = _spot(was.edge, was.at, item.shapes[i], i); cost = tier(item.shapes[i], i) * 3000 }
    }
    item.shapes.forEach(function (s, i) {
        var worth = tier(s, i) * 3000
        if (worth >= cost) return
        s.edges.forEach(function (e) {
            var at = nearestFree(o, e, s, flat(e) ? heart.x : heart.y, blocks, margin)
            if (at === null) return
            var spot = _spot(e, Math.round(at), s, i), m = middle(rect(o, spot))
            var c = worth + Math.hypot(m.x - heart.x, m.y - heart.y) + (e === from.edge ? 30 : 90)
            if (c < cost) { best = spot; cost = c }
        })
    })
    return best
}

// neighbours on one edge move apart just enough and keep their order, if there is room for all of them
function _spread(o, row, margin) {
    if (!row.length) return
    var isFlat = flat(row[0].edge), lo = (isFlat ? o[0] : o[1]) + margin, hi = (isFlat ? o[2] : o[3]) - margin
    row.sort(function (a, b) { return a.at - b.at })
    if (row.reduce(function (n, s) { return n + long(s) + PANEL_GAP }, -PANEL_GAP) > hi - lo) return
    var end = lo
    row.forEach(function (s) { s.at = Math.max(s.at, end + long(s) / 2); end = s.at + long(s) / 2 + PANEL_GAP })
    end = hi
    row.slice().reverse().forEach(function (s) { s.at = Math.round(Math.min(s.at, end - long(s) / 2)); end = s.at - long(s) / 2 - PANEL_GAP })
}

// a widget dragged to an edge: the spot it takes there, or null when it is at none. raw: its rectangle, also past the edge;
// shapesOf(edge): its shapes for that edge; held: the edge it is at already, which lets go a little later than it takes hold
var TAKES = 10, HOLDS = 28, REACH = 240
function dock(o, raw, shapesOf, blocks, margin, held) {
    var off = { left: raw.x - o[0], right: o[2] - raw.x - raw.w, top: raw.y - o[1], bottom: o[3] - raw.y - raw.h }, m = middle(raw)
    // one as wide or as tall as the screen is always near two edges: there the pointer says which one is meant
    if (raw.px !== undefined && raw.w > (o[2] - o[0]) * 0.6) { off.left = raw.px - o[0] - 40; off.right = o[2] - raw.px - 40 }
    if (raw.py !== undefined && raw.h > (o[3] - o[1]) * 0.6) { off.top = raw.py - o[1] - 40; off.bottom = o[3] - raw.py - 40 }
    var near = EDGES.filter(function (e) { return off[e] < (e === held ? HOLDS : TAKES) }).sort(function (a, b) { return off[a] - (a === held ? 18 : 0) - off[b] + (b === held ? 18 : 0) })
    for (var i = 0; i < near.length; i++) {
        var e = near[i], list = shapesOf(e), want = flat(e) ? m.x : m.y
        for (var k = 0; k < list.length; k++) {
            if (list[k].edges.indexOf(e) < 0) continue
            var at = nearestFree(o, e, list[k], want, blocks, margin), len = flat(e) ? list[k].w : list[k].h
            if (at !== null && Math.abs(at - want) <= Math.max(REACH, len / 2)) return _spot(e, Math.round(at), list[k], k)
        }
    }
    return null
}

// where everything stands with no window open: each item: { id, rect (its place on the desktop), shapes: [{ w, h, style, edges }],
// edge (the one it was dragged to, if any) }
function homes(o, items, blocks, margin) {
    var taken = (blocks || []).slice(), out = {}, wish = {}
    items.forEach(function (it) {
        var has = function (e) { return it.shapes.findIndex(function (s) { return s.edges.indexOf(e) >= 0 }) }, best = []
        it.shapes.forEach(function (s, i) { if (tier(s, i) === 0) best = best.concat(s.edges) })
        var e = it.edge && has(it.edge) >= 0 ? it.edge : homeEdge(o, it.rect, best), i = has(e), m = middle(it.rect)
        wish[it.id] = _spot(e, flat(e) ? m.x : m.y, it.shapes[i], i)
    })
    EDGES.forEach(function (e) { _spread(o, items.map(function (it) { return wish[it.id] }).filter(function (w) { return w.edge === e }), margin) })
    items.forEach(function (it) {
        var from = wish[it.id], spot = free(o, from, taken, margin) ? from : null
        // something else stands there: the edge it was dragged to comes before a roomier shape elsewhere
        if (!spot && it.edge) spot = _best(o, { shapes: it.shapes.map(function (s) { return Object.assign({}, s, { edges: s.edges.indexOf(it.edge) >= 0 ? [it.edge] : [] }) }) }, from, null, taken, margin)
        if (!spot) spot = _best(o, it, from, null, taken, margin)
        out[it.id] = spot || Object.assign({}, from, { folded: true })
        if (spot) taken.push({ r: rect(o, spot), gap: PANEL_GAP })
    })
    return out
}

// where everything stands now. windows and bars: [{ x, y, w, h }]; was: the last answer. An item with no room is folded
// into the frame at its home. If that happens to the first one, the others give way to it.
function solve(o, items, windows, bars, was, margin) {
    var fixed = (bars || []).map(function (r) { return { r: r, gap: PANEL_GAP } }), at = homes(o, items, fixed, margin)
    var base = fixed.concat((windows || []).map(function (r) { return { r: r, gap: WINDOW_GAP } }))
    var run = function (strict) {
        var taken = base.slice(), out = {}, left = []
        var put = function (it, spot) { out[it.id] = spot; taken.push({ r: rect(o, spot), gap: PANEL_GAP }) }
        var home = function (it) {
            var h = at[it.id]
            if (h.folded || !free(o, h, taken, margin)) return false
            put(it, Object.assign({}, h, { home: true }))
            return true
        }
        items.forEach(function (it) { if (strict || !home(it)) left.push(it) })
        left.forEach(function (it) {
            if (strict && home(it)) return
            var spot = _best(o, it, at[it.id], was && was[it.id], taken, margin)
            if (spot) put(it, spot)
            else out[it.id] = Object.assign({}, at[it.id], { folded: true })
        })
        return out
    }
    var res = run(false)
    if (items.length > 1 && res[items[0].id].folded) { var again = run(true); if (!again[items[0].id].folded) return again }
    return res
}

function same(a, b) {
    return !!a && !!b && !!a.folded === !!b.folded && a.edge === b.edge && Math.abs(a.at - b.at) < 1 && a.w === b.w && a.h === b.h && a.style === b.style
}

// ── travelling ──────────────────────────────────────────────────────────────────────────────────
// What is drawn: { edge, at, len, deep, ink (how much of the content shows), spot (whose content that is) }
function resting(spot) {
    return { edge: spot.edge, at: spot.at, len: long(spot), deep: spot.folded ? 0 : deep(spot), ink: spot.folded ? 0 : 1, spot: spot }
}
function drawnRect(o, d) { return rect(o, { edge: d.edge, at: d.at, w: d.len, h: d.len }, d.deep) }

// slide along the edge when the way there is clear, otherwise back into the frame and out again somewhere else.
// others: the screen rectangles of everything else that hangs from the frame
function journey(o, now, spot, others) {
    var kind = "turn"
    if (now.deep > 1 && !spot.folded && now.edge === spot.edge) {
        var a = drawnRect(o, now), b = rect(o, spot), x = Math.min(a.x, b.x), y = Math.min(a.y, b.y)
        var way = { x: x, y: y, w: Math.max(a.x + a.w, b.x + b.w) - x, h: Math.max(a.y + a.h, b.y + b.h) - y }
        if (!others.some(function (r) { return hits(way, r, 6) })) kind = "slide"
    }
    return { kind: kind, from: now, to: spot, k: now.deep > 1 || kind === "slide" ? 0 : 0.38, ms: kind === "slide" ? 520 : 760 }
}

function easeIn(k) { return k * k * (1.6 - 0.6 * k) }
function back(k) { var s = 1.1, q = k - 1; return 1 + (s + 1) * q * q * q + s * q * q }      // arrives with a small overshoot
function mix(a, b, k) { return a + (b - a) * k }

// one step of a journey; "clear": nothing stands any more where it comes out. Returns { trip (null at the end), drawn }
function step(trip, dt, clear) {
    var k = Math.min(1, trip.k + dt * 1000 / trip.ms), a = trip.from, to = resting(trip.to), swap = a.spot !== trip.to && !(a.spot.w === trip.to.w && a.spot.h === trip.to.h && a.spot.style === trip.to.style)
    var next = Object.assign({}, trip, { k: k })
    if (trip.kind === "slide") {
        if (k >= 1) return { trip: null, drawn: to }
        var q = back(k)
        return { trip: next, drawn: { edge: to.edge, at: mix(a.at, to.at, q), len: Math.max(20, mix(a.len, to.len, q)), deep: Math.max(2, mix(a.deep, to.deep, q)),
            ink: !swap ? Math.min(1, a.ink + k * 3) : k < 0.3 ? a.ink * (1 - k / 0.3) : clamp((k - 0.4) / 0.4, 0, 1), spot: swap && k < 0.3 ? a.spot : trip.to } }
    }
    if (k < 0.38) return { trip: next, drawn: Object.assign({}, a, { deep: a.deep * (1 - easeIn(k / 0.38)), ink: a.ink * clamp(1 - k / 0.38 * 1.6, 0, 1) }) }
    if (trip.to.folded) return { trip: null, drawn: to }
    if (!clear) return { trip: Object.assign({}, trip, { k: 0.38 }), drawn: Object.assign({}, to, { deep: 0, ink: 0 }) }
    if (k >= 1) return { trip: null, drawn: to }
    return { trip: next, drawn: Object.assign({}, to, { deep: to.deep * back((k - 0.38) / 0.62), ink: clamp((k - 0.55) / 0.35, 0, 1) }) }
}

// what the frame draws of them, per edge (Geometry.cutoutBays, opts.panels): apart from each other even in passing
function bays(list) {
    var out = { top: [], right: [], bottom: [], left: [] }
    list.forEach(function (d) { if (d.deep >= 1) out[d.edge].push({ x0: d.at - d.len / 2, x1: d.at + d.len / 2, depth: d.deep, radius: RADIUS }) })
    EDGES.forEach(function (e) {
        var row = out[e].sort(function (a, b) { return a.x0 - b.x0 })
        for (var i = 1; i < row.length; i++) if (row[i].x0 < row[i - 1].x1 + 4) {
            var m = (Math.max(row[i].x0, row[i - 1].x0) + Math.min(row[i - 1].x1, row[i].x1)) / 2
            row[i - 1].x1 = Math.min(row[i - 1].x1, m - 2); row[i].x0 = Math.max(row[i].x0, m + 2)
        }
        out[e] = row.filter(function (b) { return b.x1 - b.x0 >= 16 })
    })
    return out
}
