.pragma library

// Plates — the button styles of a bar (geometry "buttonStyle"): the outline of one button. Pure (tools/plates-check.mjs).
//   tile     two opposite corners cut           glass    a clear drop with a bright rim     blade  a slanted outline
//   disc     a solid round button               key      a key cap with a darker foot       light  a line in the accent colour, one corner cut
//   segments buttons joined into one block      outline  a pill drawn with one line
// "" keeps what the bar's own corners say (Module.wellRadius / wellCut / wellSkew).

var kinds = ["tile", "glass", "blade", "disc", "key", "light", "segments", "outline"]
var names = { "": "LIKE THE BAR", tile: "CUT TILE", glass: "GLASS DROP", blade: "BLADE", disc: "SOLID DISC", key: "KEY CAP", light: "LIGHT LINE", segments: "SEGMENTS", outline: "OUTLINE PILL" }
var LEAN = 8                       // how far a blade leans
var FOOT = 2                       // the key cap's foot

function known(k) { return kinds.indexOf(String(k || "")) >= 0 }
// drawn as one line around nothing
function open(k) { return k === "blade" || k === "light" || k === "outline" }
function round(k) { return k === "glass" || k === "disc" || k === "outline" }
// px between two buttons of a row
function gap(k, usual) { return k === "segments" ? 2 : k === "blade" ? Math.max(2, usual - 2) : usual }
// room a button needs at its ends besides its padding
function air(k) { return k === "blade" ? 5 : round(k) ? 2 : 0 }

// The outline, w × h, `i` px inside it. o: { first, last (ends of a joined row), corner ("tl" … the corner a slanted plate
// cuts off), cut (px), standing (in a column: no slant, no joined rows) }
function pts(kind, w, h, i, o) {
    o = o || {}
    const x0 = i, y0 = i, x1 = w - i, y1 = h - i, lim = Math.min(w, h), c = Math.min(kind === "light" ? 7 : 8, lim * 0.32)
    const p = (x, y, r) => ({ x: x, y: y, r: Math.max(0, (r || 0) - i) })
    if (kind === "blade" && !o.standing) {
        const s = Math.min(LEAN, w * 0.3)
        return [p(x0 + s, y0, 2), p(x1, y0, 2), p(x1 - s, y1, 2), p(x0, y1, 2)]
    }
    let q = kind === "tile" ? [0, c, 0, c] : kind === "light" ? [0, c, 0, 0] : kind === "blade" ? [c, 0, c, 0] : [0, 0, 0, 0]       // tl tr br bl
    const r = round(kind) ? lim / 2 : kind === "key" ? 8 : 0
    let rs = [r, r, r, r]
    if (kind === "segments") { const a = o.first === false ? 2 : 9, b = o.last === false ? 2 : 9; rs = o.standing ? [a, a, b, b] : [a, b, b, a] }
    const at = ["tl", "tr", "br", "bl"].indexOf(o.corner)
    if (at >= 0 && o.cut > 0) { q = q.slice(); q[at] = Math.max(q[at], Math.min(o.cut, lim * 0.62)); rs[at] = 0 }
    const out = []
    const turn = (n, x, y, inX, inY, first) => {
        if (q[n] <= 0) { out.push(p(x, y, rs[n])); return }
        const flat = p(x + inX * q[n], y, 0), up = p(x, y + inY * q[n], 0)
        out.push(first ? up : flat, first ? flat : up)
    }
    turn(0, x0, y0, 1, 1, true); turn(1, x1, y0, -1, 1, false); turn(2, x1, y1, -1, -1, true); turn(3, x0, y1, 1, -1, false)
    return out
}
