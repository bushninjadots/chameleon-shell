.pragma library

// SideInkLogic — the Bento slab's ink grains (SideInk draws them on one Canvas): pure spawn / step / paint, deterministic
// with a seed. Grains are Inkform's (InkformField.paintBursts): 1.6-3 px squares of Theme.text through an alpha ramp (alpha 0.7-1).
// A grain is { x, y, vx, vy, age, life, size, a0 } in px, px/s and seconds; a homing grain (spawnStream, spawnFlight)
// also carries ox, oy, tx, ty (and io: ease in-out) and moves from (ox, oy) to (tx, ty) over its life instead of drifting.
// All spawns take k, the motion scale (Theme.animMs(1000) / 1000): lives scale with it (capped at 1: textScale, so
// no grain lives past 0.5 s), and k = 0 (reduced motion) spawns nothing.

var CAP = 300          // grains alive at once per panel: holds 120 fps on a Canvas
var GRAVITY = 70       // px/s²: ink settles a little as it fades
var DRAG = 0.94        // velocity kept per 1/60 s

// mulberry32: a small seeded generator, so a spawn is the same for the same seed (tests, replays)
function rng(seed) {
    var s = (Number(seed) >>> 0) || 1
    return function () {
        s = (s + 0x6D2B79F5) >>> 0
        var t = s
        t = Math.imul(t ^ (t >>> 15), t | 1)
        t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296
    }
}
function count(n, k) { return k === 0 || !(n > 0) ? 0 : Math.min(CAP, Math.floor(n)) }
function scale(k) { return k === undefined || k === null ? 1 : Math.max(0, Number(k) || 0) }
// every effect drifts over the panel's text: no grain outlives 0.5 s, whatever the speed preset (k capped at 1)
function textScale(k) { return Math.min(1, scale(k)) }
function grain(r, x, y, vx, vy, life) {
    var sz = 1.6 + r() * 1.4, a = 0.7 + r() * 0.3
    return { x: x, y: y, vx: vx, vy: vy, age: 0, life: life, size: sz, a0: a, prism: a > 0.91 }
}

// the edge line sprays into the panel: edge { x, y, len, dir } (dir +1 = rightwards, -1 = leftwards)
function spawnLine(edge, n, seed, k) {
    k = textScale(k); n = count(n, k)
    var r = rng(seed), out = [], dir = edge.dir < 0 ? -1 : 1
    for (var i = 0; i < n; i++)
        out.push(grain(r, edge.x + (r() - 0.5) * 2, edge.y + r() * edge.len, dir * (40 + r() * 140), (r() - 0.5) * 50,
                       (0.30 + r() * 0.20) * k))
    return out
}

// a puff out of a rect (a caret, a ticked row): { x, y, w, h }, outward from its centre
function spawnBurst(rect, n, seed, k) {
    k = textScale(k); n = count(n, k)
    var r = rng(seed), out = [], cx = rect.x + rect.w / 2, cy = rect.y + rect.h / 2
    for (var i = 0; i < n; i++) {
        var x = rect.x + r() * rect.w, y = rect.y + r() * rect.h, ang = Math.atan2(y - cy, x - cx) + (r() - 0.5) * 1.2
        var sp = 30 + r() * 90
        out.push(grain(r, x, y, Math.cos(ang) * sp, Math.sin(ang) * sp - 20, (0.22 + r() * 0.2) * k))
    }
    return out
}

// a cloud made of text: mask = [[x, y], ...] (glyph pixels, same coordinates) or nothing (the rect then); a gentle lift
function spawnFromText(rect, mask, n, seed, k) {
    k = textScale(k); n = count(n, k)
    var r = rng(seed), out = [], has = mask && mask.length > 0
    for (var i = 0; i < n; i++) {
        var m = has ? mask[Math.floor((i + r()) * mask.length / n) % mask.length] : null
        var x = m ? m[0] + (r() - 0.5) : rect.x + r() * rect.w, y = m ? m[1] + (r() - 0.5) : rect.y + r() * rect.h
        out.push(grain(r, x, y, (r() - 0.5) * 24, -8 - r() * 26, (0.26 + r() * 0.18) * k))
    }
    return out
}

// the close: grains from all over the rect stream back into the edge line at x = edgeX
function spawnStream(rect, edgeX, n, seed, k) {
    k = textScale(k); n = count(n, k)
    var r = rng(seed), out = []
    for (var i = 0; i < n; i++) {
        var g = grain(r, rect.x + r() * rect.w, rect.y + r() * rect.h, 0, 0, (0.22 + r() * 0.12) * k)
        g.ox = g.x; g.oy = g.y; g.tx = edgeX + (r() - 0.5) * 2; g.ty = g.y + (r() - 0.5) * 30
        out.push(g)
    }
    return out
}

// a line of text flying as a cloud: grains from its glyphs (mask, or the rect) ease in and out by to { dx, dy } onto the
// same glyphs in their new place, fading as they land (≤ 0.38 s: the crisp text shows when they are down)
function spawnFlight(rect, mask, to, n, seed, k) {
    k = textScale(k); n = count(n, k)
    var r = rng(seed), out = [], has = mask && mask.length > 0, dx = Number(to && to.dx) || 0, dy = Number(to && to.dy) || 0
    for (var i = 0; i < n; i++) {
        var m = has ? mask[Math.floor((i + r()) * mask.length / n) % mask.length] : null
        var x = m ? m[0] + (r() - 0.5) : rect.x + r() * rect.w, y = m ? m[1] + (r() - 0.5) : rect.y + r() * rect.h
        var g = grain(r, x, y, 0, 0, (0.30 + r() * 0.08) * k)
        g.ox = x; g.oy = y; g.tx = x + dx; g.ty = y + dy; g.io = true
        out.push(g)
    }
    return out
}

// advance every grain by dt seconds; the dead are dropped (in place: the same array comes back)
function step(ps, dt) {
    if (!ps) return []
    var w = 0, keep = Math.pow(DRAG, dt * 60)
    for (var i = 0; i < ps.length; i++) {
        var p = ps[i]
        p.age += dt
        if (p.age >= p.life) continue
        if (p.tx !== undefined) {
            var u = p.age / p.life, e = !p.io ? u * u * u   // ease in: it gathers, then rushes into the line
                : u < 0.5 ? 4 * u * u * u : 1 - Math.pow(2 - 2 * u, 3) / 2   // a flight eases in and out
            p.x = p.ox + (p.tx - p.ox) * e
            p.y = p.oy + (p.ty - p.oy) * e
        } else {
            p.vx *= keep
            p.vy = p.vy * keep + GRAVITY * dt
            p.x += p.vx * dt
            p.y += p.vy * dt
        }
        ps[w++] = p
    }
    ps.length = w
    return ps
}

function alive(ps) { return !!ps && ps.length > 0 }

// add fresh grains; over the cap the oldest go
function merge(ps, fresh, cap) {
    var out = ps || [], c = cap > 0 ? cap : CAP
    for (var i = 0; i < fresh.length; i++) out.push(fresh[i])
    if (out.length > c) out.splice(0, out.length - c)
    return out
}

// the grain's opacity now: full at birth, gone at the end of its life
function alpha(p) {
    var u = Math.min(1, Math.max(0, p.age / p.life))
    return p.tx !== undefined ? p.a0 * (1 - u * u * u) : p.a0 * Math.pow(1 - u, 1.5)
}

// draw every grain: ramp[i] / prismRamp[i] is the ink or Matugen accent colour at alpha i / 100
function paint(c, ps, ramp, prismRamp) {
    if (!ps) return
    for (var i = 0; i < ps.length; i++) {
        var p = ps[i], a = Math.round(alpha(p) * 100)
        if (a <= 0) continue
        var pal = (prismRamp && p.prism) ? prismRamp : ramp
        c.fillStyle = pal[a > 100 ? 100 : a]
        c.fillRect(p.x - p.size / 2, p.y - p.size / 2, p.size, p.size)
    }
}
