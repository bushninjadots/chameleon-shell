.pragma library

// RoomLayout — where a window you carry would land among the tiles of a workspace, before you let it go. It follows
// Hyprland's dwindle layout: every tile is one half of a split, a window joins by splitting one tile, and what it leaves
// behind goes to the other half. Rectangles are RoomMath's: the middle on the plane, then width and height.

const MIDDLE = 0.38         // this far from a tile's middle, of half its size, still means "join it as a tab"

function box(w) { return { x0: w.x - w.w / 2, y0: w.y - w.h / 2, x1: w.x + w.w / 2, y1: w.y + w.h / 2 } }
function rect(b) { return { x: (b.x0 + b.x1) / 2, y: (b.y0 + b.y1) / 2, w: b.x1 - b.x0, h: b.y1 - b.y0 } }
function inside(b, x, y) { return x >= b.x0 && x <= b.x1 && y >= b.y0 && y <= b.y1 }

// the tiles of a workspace without the window in your hand; a group it is part of keeps its place under another tab's name
function tiles(wins, ws, held) {
    const out = []
    for (const a in wins) {
        const w = wins[a]
        if (w.ws !== ws || w.floating) continue
        if (w.full) return []
        if (a !== held) out.push({ addr: a, box: box(w) })
        else if (w.tabs.length) out.push({ addr: w.tabs[0], box: box(w) })
    }
    return out
}
// the space Hyprland leaves between two tiles, read off the real ones
function gapOf(wins) {
    let gap = -1
    for (const a in wins) for (const b in wins) {
        const p = wins[a], q = wins[b]
        if (a === b || p.ws !== q.ws || p.floating || q.floating) continue
        const dx = q.x - q.w / 2 - p.x - p.w / 2, dy = q.y - q.h / 2 - p.y - p.h / 2
        for (const d of [dx, dy]) if (d >= 0 && d < 200 && (gap < 0 || d < gap)) gap = d
    }
    return gap < 0 ? 12 : gap
}

// ── the splits ── rebuilt from the rectangles: { a } a tile, or { across, k, one, two } with `one` left or on top taking k
function tree(list, b) {
    if (list.length === 1) return { a: list[0].addr }
    let best = null
    for (const across of [true, false]) {
        const lo = across ? "x0" : "y0", hi = across ? "x1" : "y1", from = b[lo], size = b[hi] - b[lo]
        const sorted = list.slice().sort((p, q) => p.box[lo] - q.box[lo])
        let end = -1e9
        for (let i = 1; i < sorted.length; i++) {
            end = Math.max(end, sorted[i - 1].box[hi])
            if (sorted[i].box[lo] < end - 2) continue
            const cut = (end + sorted[i].box[lo]) / 2, k = (cut - from) / size
            if (!best || Math.abs(k - 0.5) < Math.abs(best.k - 0.5) - 0.01) best = { across: across, k: k, cut: cut, l: sorted.slice(0, i), r: sorted.slice(i) }
        }
    }
    if (!best) return null
    const p = Object.assign({}, b), q = Object.assign({}, b)
    if (best.across) p.x1 = q.x0 = best.cut; else p.y1 = q.y0 = best.cut
    const one = tree(best.l, p), two = tree(best.r, q)
    return one && two ? { across: best.across, k: best.k, one: one, two: two } : null
}
function without(t, addr) {
    if (t.a !== undefined) return t.a === addr ? null : t
    const one = without(t.one, addr), two = without(t.two, addr)
    return !one ? two : !two ? one : { across: t.across, k: t.k, one: one, two: two }
}
// `free`: a split keeps its direction (dwindle:preserve_split); otherwise it follows the shape of its space
function lay(t, b, free, out) {
    if (t.a !== undefined) { out[t.a] = b; return out }
    const w = b.x1 - b.x0, h = b.y1 - b.y0, across = free ? t.across : w >= h, p = Object.assign({}, b), q = Object.assign({}, b)
    if (across) p.x1 = q.x0 = b.x0 + w * t.k; else p.y1 = q.y0 = b.y0 + h * t.k
    lay(t.one, p, free, out); lay(t.two, q, free, out)
    return out
}
function grow(b, d) { return { x0: b.x0 - d, y0: b.y0 - d, x1: b.x1 + d, y1: b.y1 + d } }
// the tiles of a workspace once the window in your hand has left it: { address: box }
function base(wins, ws, held, free) {
    const list = tiles(wins, ws, held), out = {}, w = wins[held]
    for (const t of list) out[t.addr] = t.box
    if (!list.length || !w || w.ws !== ws || w.floating || w.tabs.length) return out
    const g = gapOf(wins) / 2, all = list.concat([{ addr: held, box: box(w) }]).map(t => ({ addr: t.addr, box: grow(t.box, g) })), b = Object.assign({}, all[0].box)
    for (const t of all) { b.x0 = Math.min(b.x0, t.box.x0); b.y0 = Math.min(b.y0, t.box.y0); b.x1 = Math.max(b.x1, t.box.x1); b.y1 = Math.max(b.y1, t.box.y1) }
    const whole = tree(all, b)
    if (!whole) return out
    const now = lay(without(whole, held), b, free, {})
    for (const a in now) out[a] = grow(now[a], -g)
    return out
}

// ── what the pointer asks for ── x, y on the plane: null (no tiles there), { own } where it came from, or { on, side }
function spot(wins, held, ws, x, y, free) {
    const w = wins[held]
    if (w && w.ws === ws && !w.tabs.length && inside(box(w), x, y)) return { own: true }
    const list = tiles(wins, ws, held)
    let best = null, far = 1e18
    for (const t of list) {
        const dx = Math.max(t.box.x0 - x, 0, x - t.box.x1), dy = Math.max(t.box.y0 - y, 0, y - t.box.y1), d = dx * dx + dy * dy
        if (d < far) { far = d; best = t }
    }
    if (!best) return null
    const b = best.box, u = (2 * x - b.x0 - b.x1) / (b.x1 - b.x0), v = (2 * y - b.y0 - b.y1) / (b.y1 - b.y0)
    if (Math.abs(u) < MIDDLE && Math.abs(v) < MIDDLE) return { on: best.addr, side: "tab" }
    const now = base(wins, ws, held, free)[best.addr], across = free ? Math.abs(u) > Math.abs(v) : now.x1 - now.x0 > now.y1 - now.y0
    return { on: best.addr, side: across ? (u < 0 ? "left" : "right") : v < 0 ? "up" : "down" }
}

// ── what it will look like ── { rects: address to { x, y, w, h }, hole: { ws, x, y, w, h, tabs } or null }
function plan(wins, held, ws, on, side, screen, free) {
    const w = wins[held], rects = {}
    let hole = null
    if (!w || !(ws > 0)) return null
    const put = m => { for (const a in m) rects[a] = rect(m[a]) }
    if (w.ws !== ws || side === "float" || on) put(base(wins, w.ws, held, free))
    if (side === "float") hole = { ws: ws, x: 0, y: 0, w: screen.w * 0.6, h: screen.h * 0.65, tabs: 0 }
    else if (on) {
        const all = base(wins, ws, held, free), b = all[on]
        if (!b) return null
        const g = gapOf(wins) / 2, mine = Object.assign({}, b), its = Object.assign({}, b), mx = (b.x0 + b.x1) / 2, my = (b.y0 + b.y1) / 2
        if (side === "left") { mine.x1 = mx - g; its.x0 = mx + g }
        else if (side === "right") { mine.x0 = mx + g; its.x1 = mx - g }
        else if (side === "up") { mine.y1 = my - g; its.y0 = my + g }
        else if (side === "down") { mine.y0 = my + g; its.y1 = my - g }
        all[on] = its
        put(all)
        hole = Object.assign(rect(mine), { ws: ws, tabs: side === "tab" ? (wins[on] ? wins[on].tabs.length + 2 : w.tabs.length + 1) : 0 })
    }
    return { rects: rects, hole: hole }
}
