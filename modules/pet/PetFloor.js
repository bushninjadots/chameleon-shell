.pragma library
// PetFloor — where the desk pet may go on the floor strip (spec: docs/superpowers/specs/2026-12-01-desk-pet-v2-design.md).
// All x values are screen px along the floor. Checked by tools/pet-check.mjs.

var CARD_W = 244, CARD_H = 156, PAD = 12, DECAL_CARD_X1 = 260, CORNER = 360, HOP_MIN = 60, HOP_SPAN = 160, HOME_INSET = 24

// HUD cards (same size and clamping DecalLayer uses) and the bottom-left decal card that sit on the floor,
// as merged, sorted x-intervals the pet keeps out of
function keepOuts(frames, screen, floor, decalsLeft) {
    var out = []
    for (var k in (frames || {})) {
        var f = frames[k]
        if (!f || f.visible !== true) continue
        var fx = Math.max(8, Math.min(Math.max(8, screen.w - CARD_W - 8), Number(f.x) || 0))
        var fy = Math.max(8, Math.min(Math.max(8, screen.h - CARD_H - 8), Number(f.y) || 0))
        if (fy - PAD < floor.top + floor.h && fy + CARD_H + PAD > floor.top) out.push({ x0: fx - PAD, x1: fx + CARD_W + PAD })
    }
    if (decalsLeft) out.push({ x0: 0, x1: DECAL_CARD_X1 })
    out.sort(function (a, b) { return a.x0 - b.x0 })
    var merged = []
    for (var i = 0; i < out.length; i++) {
        var last = merged[merged.length - 1]
        if (last && out[i].x0 <= last.x1) last.x1 = Math.max(last.x1, out[i].x1)
        else merged.push({ x0: out[i].x0, x1: out[i].x1 })
    }
    return merged
}

function _blocked(t, kos) { for (var i = 0; i < kos.length; i++) if (t > kos[i].x0 && t < kos[i].x1) return kos[i]; return null }
function _clamp(t, r, w) { return Math.max(r, Math.min(w - r, t)) }

// next hop: 60–220px to one side, kept on the floor and out of keep-outs (pushed to the near edge, else the other way)
function hopTarget(x, w, r, kos, rand, home) {
    if (home) return w - r - HOME_INSET
    var d = HOP_MIN + ((rand * 13.37) % 1) * HOP_SPAN, dir = rand < 0.5 ? -1 : 1
    for (var attempt = 0; attempt < 2; attempt++) {
        var t = _clamp(x + dir * d, r, w)
        var k = _blocked(t, kos || [])
        if (k) t = dir > 0 ? k.x0 : k.x1
        t = _clamp(t, r, w)
        if (!_blocked(t, kos || []) && Math.abs(t - x) >= 1) return t
        dir = -dir
    }
    return x
}

function nearCorner(x, w) { return x > w - CORNER }

// the window on the focused workspace that covers the floor at x (its bottom edge is where a peek pops up)
function covered(x, clients, floor, wsId) {
    var y = floor.top + floor.h / 2
    for (var i = 0; i < (clients || []).length; i++) {
        var c = clients[i]
        if (!c || !c.at || !c.size || !c.workspace || c.workspace.id !== wsId) continue
        var x0 = c.at[0], x1 = c.at[0] + c.size[0], y0 = c.at[1], y1 = c.at[1] + c.size[1]
        if (x >= x0 && x <= x1 && y >= y0 && y <= y1) return { bottom: y1, x0: x0, x1: x1 }
    }
    return null
}
