.pragma library

// CornerShapes — the four shapes of a corner piece (modules/CornerDock.qml) and where its modules sit. Pure (tools/corner-shapes-check.mjs).
// Everything is laid out as if the piece sat in the top left corner, with that corner at 0,0; the outline and the places are mirrored after.
// The first module is the hub: it shows its large face (modules/bar/HubFace.qml). The rest are small cells.
//   quarter  a quarter circle, the hub deep in the corner, the cells along the curve
//   bracket  one piece along both edges, the hub in the elbow, the cells shared by the two arms
//   wedge    a plate cut at one angle, the cells in rows that get shorter towards the cut
//   island   a tile of its own with the same gap on both sides, the hub on top, the cells in rows of three

var kinds = ["quarter", "bracket", "wedge", "island"]
var CELL = 32, GAP = 6, TALL = 44
// what earlier versions saved
var older = { semicircle: "quarter", concave: "bracket", round: "bracket", pill: "bracket", chamfer: "wedge", cut: "wedge" }
// modules with a large face, in the order they are taken for the hub
var faces = ["workspaces", "clock", "weather", "player"]

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
function kindOf(style, cut) {
    const s = String(style || "auto")
    return kinds.indexOf(s) >= 0 ? s : older[s] || (cut ? "wedge" : "quarter")
}
// the module that is large: the first one with a face of its own, else the first one
function hubIndex(keys) {
    const i = (keys || []).findIndex(k => faces.indexOf(String(k)) >= 0)
    return i < 0 ? 0 : i
}

// an outline as segments: { x, y } a line, with cx, cy a curve, with rad an arc
function rounded(pts, closed) {
    const out = [], n = pts.length
    for (let i = 0; i < n; i++) {
        const p = pts[i], a = pts[(i + n - 1) % n], b = pts[(i + 1) % n], ends = !closed && (i === 0 || i === n - 1)
        const la = Math.hypot(a.x - p.x, a.y - p.y), lb = Math.hypot(b.x - p.x, b.y - p.y), r = ends ? 0 : Math.min(p.r || 0, la / 2, lb / 2)
        if (r < 0.5) { out.push({ x: p.x, y: p.y }); continue }
        out.push({ x: p.x + (a.x - p.x) * r / la, y: p.y + (a.y - p.y) * r / la })
        out.push({ cx: p.x, cy: p.y, x: p.x + (b.x - p.x) * r / lb, y: p.y + (b.y - p.y) * r / lb })
    }
    return out
}
function pt(x, y, r) { return { x: x, y: y, r: r || 0 } }
const small = c => c.h <= TALL && c.w <= TALL
const box = c => small(c) ? { w: CELL, h: CELL } : { w: Math.max(CELL, c.w), h: c.h }

function quarter(cells, hub) {
    const e = cells.length, F = 16
    if (!e) {
        const R = Math.max(74, Math.hypot(hub.w + 14, hub.h + 14) * 0.94)
        return { hub: pt(Math.max(R * 0.4, hub.w / 2 + 8), Math.max(R * 0.4, hub.h / 2 + 8)), at: [], line: arc(R, F), w: R + F, h: R + F, depth: Math.round(R * 0.6), R: R }
    }
    const b = cells.map(box), c0 = Math.max(hub.w, hub.h)
    // how much of the curve a cell takes at an angle
    const span = (c, t) => c.w === c.h ? c.w : c.w * Math.abs(Math.sin(t)) + c.h * Math.abs(Math.cos(t))
    let g = Math.max(84, c0 + CELL)
    const hits = (p, i, q, j) => small(cells[i]) && small(cells[j]) ? Math.hypot(p.x - q.x, p.y - q.y) < CELL + 2
        : Math.abs(p.x - q.x) < (b[i].w + b[j].w) / 2 + 3 && Math.abs(p.y - q.y) < (b[i].h + b[j].h) / 2 + 3
    // a hub's face is a soft shape: its corners may come near a cell, its middle may not
    const nearHub = (p, i) => { const k = Math.max(g * 0.36, c0 / 2 + 8); return Math.abs(p.x - k) < (b[i].w + hub.w) / 2 + 5 && Math.abs(p.y - k) < (b[i].h + hub.h) / 2 + 5 }
    let t = [], at = []
    for (let pass = 0; pass < 120; pass++, g += 2) {
        // the first and the last cell keep 5 px to the edge of the screen
        const first = Math.asin(clamp((b[0].h / 2 + 4) / g, 0, 1)), last = Math.PI / 2 - Math.asin(clamp((b[e - 1].w / 2 + 4) / g, 0, 1))
        const need = [0]
        for (let i = 1; i < e; i++) {
            const mid = first + (last - first) * (i - 0.5) / (e - 1)
            need.push(need[i - 1] + (span(b[i - 1], mid) + span(b[i], mid)) / 2 + GAP)
        }
        const total = need[e - 1], room = (last - first) * g
        t = e === 1 ? [Math.PI / 4] : need.map(v => first + (last - first) * v / total)
        at = t.map(a => pt(g * Math.cos(a), g * Math.sin(a)))
        if (total <= room + 0.5 && !at.some((p, i) => nearHub(p, i) || at.some((q, j) => j > i && hits(p, i, q, j)))) break
    }
    const R = Math.max(g + 25, ...at.map((p, i) => small(cells[i]) ? 0 : Math.hypot(p.x + b[i].w / 2, p.y + b[i].h / 2) + 4))
    const k = Math.max(g * 0.36, c0 / 2 + 8)
    return { hub: pt(k, k), at: at, line: arc(R, F), w: R + F, h: R + F, depth: 44, R: R }
}
function arc(R, F) {
    const a = 0.2, px = R * Math.cos(a), py = R * Math.sin(a)
    return [{ x: R + F, y: 0 }, { cx: R + 1, cy: 0, x: px, y: py }, { rad: R, x: py, y: px }, { cx: 0, cy: R + 1, x: 0, y: R + F }]
}

function bracket(cells, hub) {
    const H = Math.max(hub.w, hub.h, 42) + 18, b = cells.map(box)
    // a tall module stands in the upright arm, a wide one lies in the level one, the rest even them out
    const len = [0, 0], arms = b.map((c, i) => {
        const s = small(cells[i]) ? (len[1] < len[0] ? 1 : 0) : c.h > c.w ? 1 : 0
        len[s] += (s ? c.h : c.w) + GAP
        return s
    })
    const T = Math.max(CELL + 10, ...b.map((c, i) => (arms[i] ? c.w : c.h) + 10))
    const at = [], used = [0, 0]
    b.forEach((c, i) => {
        const s = arms[i], along = s ? c.h : c.w, m = H + used[s] + along / 2
        at.push(s ? pt(T / 2, m) : pt(m, T / 2))
        used[s] += along + GAP
    })
    // an arm: from the edge of the screen, along its far end and back to the elbow
    const arm = u => u > 0 ? [pt(H + u + 24, 0), pt(H + u + 6, 0, 16), pt(H + u - 5, T, 15), pt(H + 16, T, 14)] : [pt(H + 24, 0), pt(H + 6, 0, 14)]
    const down = arm(used[1]).map(p => pt(p.y, p.x, p.r)).reverse()
    const pts = arm(used[0]).concat([pt(H - 5, H - 5, len[0] && len[1] ? 12 : 24)], down)
    return { hub: pt(H / 2 - 2, H / 2 - 2), at: at, pts: pts, line: rounded(pts, false), w: pts[0].x, h: pts[pts.length - 1].y, depth: cells.length ? T : H, H: H, T: T }
}

function wedge(cells, hub) {
    const c = CELL + 4, p = 9, taken = {}, places = []
    const need = v => Math.max(1, Math.ceil((v - 4) / c))
    const hw = Math.max(need(hub.w), cells.length ? 2 : 1), hh = Math.max(need(hub.h), cells.length ? 2 : 1)
    const free = (r, q, h, w) => { for (let i = 0; i < h; i++) for (let j = 0; j < w; j++) if (taken[(r + i) + ":" + (q + j)]) return false; return true }
    const take = (r, q, h, w) => { for (let i = 0; i < h; i++) for (let j = 0; j < w; j++) taken[(r + i) + ":" + (q + j)] = true }
    take(0, 0, hh, hw)
    const wants = cells.map((cell, i) => { const b = box(cell); return { i: i, w: need(b.w), h: need(b.h) } })
    for (const n of wants) {
        let best = null
        for (let s = 0; s < 24 && !best; s++) for (let r = 0; r <= s; r++) {
            const q = s - r, score = Math.abs(r - q) + (r > q ? 0.5 : 0)
            if (free(r, q, n.h, n.w) && (!best || score < best.score)) best = { r: r, q: q, score: score }
        }
        take(best.r, best.q, n.h, n.w)
        places[n.i] = { r: best.r, q: best.q, w: n.w, h: n.h }
    }
    // the cut runs through the corners of the outermost cells, so those are cut along with it
    const reach = Math.max(0, ...places.map(o => o.r + o.h + o.q + o.w))
    const D = Math.max(cells.length ? (reach - 0.38) * c + p * 2 : 0, (hub.w + hub.h) * 0.94 + p * 2 + 8, 92)
    const at = places.map(o => pt(p + (o.q + o.w / 2) * c, p + (o.r + o.h / 2) * c))
    at.forEach((q, i) => {
        const b = box(cells[i]), over = q.x + b.w / 2 + q.y + b.h / 2 - (D - 7)
        if (over > 1) q.cut = Math.min(20, over)
    })
    const lone = !cells.length
    return { hub: lone ? pt(p + hub.w / 2, p + hub.h / 2) : pt(p + hw * c / 2 - 2, p + hh * c / 2 - 2), at: at,
             line: [{ x: D, y: 0 }, { x: 0, y: D }], w: D, h: D, depth: 44, D: D }
}

function island(cells, hub, gap) {
    const m = gap, W = Math.max(132, hub.w + 24), inner = W - 16, head = Math.max(46, hub.h) + 14, at = []
    let y = m + head, row = []
    const flush = () => {
        if (!row.length) return
        const all = row.every(o => o.small), free = inner - (row.length - 1) * GAP, tall = Math.max(...row.map(o => o.b.h))
        let x = m + 8
        const natural = row.reduce((s, o) => s + o.b.w, 0) + (row.length - 1) * GAP
        if (!all) x += Math.max(0, (inner - natural) / 2)
        for (const o of row) {
            const w = all ? free / row.length : o.b.w
            at[o.i] = pt(x + w / 2, y + tall / 2)
            if (all) at[o.i].w = Math.floor(w)
            x += w + GAP
        }
        y += tall + GAP; row = []
    }
    cells.forEach((c, i) => {
        const b = box(c), used = row.reduce((s, o) => s + o.b.w + GAP, 0)
        if (row.length === 3 || (row.length && used + b.w > inner)) flush()
        row.push({ i: i, b: b, small: small(c) })
    })
    flush()
    const h = y - m + (cells.length ? 2 : 0)
    const pts = [pt(m, m, 26), pt(m + W, m, 17), pt(m + W, m + h, 17), pt(m, m + h, 17)]
    return { hub: pt(m + W / 2, m + head / 2 + 1), at: at, pts: pts, line: rounded(pts, true), closed: true, w: m + W, h: m + h, depth: m + h, m: m }
}

// cells, hub: { w, h } as big as they want to be. → places (at, hub), the outline's segments (line), the size (w, h),
// depth: how far down a window must start to clear the piece's level part
function layout(kind, cells, hub, gap) {
    const s = kind === "bracket" ? bracket(cells, hub) : kind === "wedge" ? wedge(cells, hub) : kind === "island" ? island(cells, hub, gap || 0) : quarter(cells, hub)
    s.kind = kinds.indexOf(kind) >= 0 ? kind : "quarter"
    s.w = Math.ceil(s.w); s.h = Math.ceil(s.h)
    return s
}

// The two paths of a layout in a piece w × h: the plate (which goes `under` px past the edges it sits on, so no line of the
// frame shows there) and its free edge, where a border is drawn. pull: moves the edge towards the corner (a second line)
function paths(s, corner, under, pull) {
    const flipX = corner[1] === "r", flipY = corner[0] === "b", k = pull || 0, o = under || 0
    const f = v => Math.round(v * 100) / 100
    const X = x => f(flipX ? s.w - x : x), Y = y => f(flipY ? s.h - y : y)
    const mid = { x: s.w / 2, y: s.h / 2 }
    const P = (x, y) => s.closed ? [X(x < mid.x ? x + k : x - k), Y(y < mid.y ? y + k : y - k)] : [X(Math.max(0, x - k)), Y(Math.max(0, y - k))]
    let edge = ""
    s.line.forEach((q, i) => {
        const to = P(q.x, q.y).join(" ")
        if (i === 0) edge = "M " + to
        else if (q.rad) edge += " A " + f(q.rad) + " " + f(q.rad) + " 0 0 " + (flipX === flipY ? 1 : 0) + " " + to
        else if (q.cx !== undefined) edge += " Q " + P(q.cx, q.cy).join(" ") + " " + to
        else edge += " L " + to
    })
    if (s.closed) return { plate: edge + " Z", edge: edge + " Z" }
    const a = s.line[0], z = s.line[s.line.length - 1]
    return { edge: edge, plate: edge + " L " + X(-o) + " " + Y(z.y) + " L " + X(-o) + " " + Y(-o) + " L " + X(a.x) + " " + Y(-o) + " Z" }
}
// a place, in the corner the piece really sits in
function place(s, corner, p) { return { x: corner[1] === "r" ? s.w - p.x : p.x, y: corner[0] === "b" ? s.h - p.y : p.y } }

// how wide the piece is at the height y (from the corner), and that as bands from the top down: where it takes the pointer
function reachAt(s, y) {
    if (s.grown) return y < (s.m || 0) + s.box.h ? (s.m || 0) + s.box.w : 0
    if (s.closed) return y < s.m ? 0 : s.w
    if (s.R) return y >= s.R ? 0 : Math.sqrt(s.R * s.R - y * y)
    if (s.D) return Math.max(0, s.D - y)
    return y < s.T ? s.pts[0].x - 20 : y < s.H ? s.H : s.T
}
function bands(s, corner, n) {
    const out = [], h = s.h / n
    for (let i = 0; i < n; i++) {
        const w = Math.ceil(Math.min(s.w, reachAt(s, i * h + (s.closed ? s.m : 1)))), y = corner[0] === "b" ? s.h - (i + 1) * h : i * h
        out.push({ x: corner[1] === "r" ? s.w - w : 0, y: Math.floor(y), w: w, h: Math.ceil(h) + 1 })
    }
    return out
}

// ── a piece that opens into its panel ───────────────────────────────────────────────────────────────────────────────
// Its modules leave the curve and stand in one row at the edge, the hub first and then in the order they have along it, so none
// crosses another. → places, the row's height and its width
function row(s, cells, hub) {
    const m = s.m || 0, turn = cells.map((c, i) => i).sort((i, j) => (s.at[i] ? s.at[i].x - s.at[i].y : 0) - (s.at[j] ? s.at[j].x - s.at[j].y : 0))
    const b = cells.map(box), h = Math.ceil(Math.max(hub.h + 12, ...b.map(c => c.h + 14), 46)), out = []
    let x = 12 + hub.w + 10
    for (const i of turn) { out[i] = pt(m + x + b[i].w / 2, m + h / 2); x += b[i].w + GAP }
    return { hub: pt(m + 12 + hub.w / 2, m + h / 2), at: out, h: h, w: x + 6 }
}
// the piece on its way (t: 0 the piece, 1 the open panel, W × H from the corner): the same outline all the way, so the edge
// swells and never jumps. w, h: always the open size, with everything measured from the corner
function bloom(s, line, W, H, t) {
    const L = (a, b) => a + (b - a) * t, F = 16, m = s.m || 0, k = Math.max(0, Math.min(1, t))
    const mixed = (a, b) => pt(L(a.x, b.x), L(a.y, b.y), Math.max(0, L(a.r, b.r)))
    const o = { kind: s.kind, w: Math.ceil(m + W + F), h: Math.ceil(m + H + F), m: s.m, closed: s.closed, grown: true, depth: s.depth }
    o.hub = mixed(s.hub, line.hub); o.at = s.at.map((p, i) => Object.assign(mixed(p, line.at[i] || p), { w: p.w ? L(p.w, CELL) : undefined, cut: (p.cut || 0) * (1 - k) }))
    if (s.R) {
        const w = L(s.R, W), h = L(s.R, H), r = L(s.R, 26), e = 0.199 * s.R
        const lean = v => Math.asin(clamp((e - (v - r)) / r, 0, 1)), a = lean(h), b = lean(w)
        const p = pt(w - r + r * Math.cos(a), Math.max(e, h - r)), q = pt(Math.max(e, w - r), h - r + r * Math.cos(b))
        o.line = [{ x: w + F, y: 0 }, { cx: w + 1, cy: 0, x: p.x, y: e }, { x: p.x, y: p.y }, { rad: r, x: q.x, y: q.y }, { x: e, y: q.y }, { cx: 0, cy: h + 1, x: 0, y: h + F }]
        o.box = { w: w, h: h, r: r }
    } else if (s.D) {
        const w = L(s.D, W), h = L(s.D, H), c = L(s.D, 20)
        o.line = [{ x: w, y: 0 }, { x: w, y: h - c }, { x: w - c, y: h }, { x: 0, y: h }]
        o.box = { w: w, h: h, cut: c }
    } else if (s.closed) {
        const w = L(s.w - m, W), h = L(s.h - m, H), r = L(17, 20)
        o.line = rounded([pt(m, m, L(26, 20)), pt(m + w, m, r), pt(m + w, m + h, r), pt(m, m + h, r)], true)
        o.box = { w: w, h: h, r: r }
    } else {
        // the bracket's two arms fill up until its elbow is the panel's free corner
        const n = s.pts.length, mid = s.pts.findIndex(p => p.x === p.y)
        const arm = (c, along, across) => c === 2 ? [pt(along + F, 0), pt(along, 0, F)] : [pt(along + F, 0), pt(along, 0, F), pt(along, across * 0.3), pt(along, across * 0.6)]
        const back = arm(n - 1 - mid, H, W).map(p => pt(p.y, p.x, p.r)).reverse()
        const to = arm(mid, W, H).concat([pt(W, H, 24)], back)
        o.line = rounded(s.pts.map((p, i) => mixed(p, to[i])), false)
        o.box = { w: L(s.H, W), h: L(s.H, H), r: L(17, 24) }
    }
    return o
}
