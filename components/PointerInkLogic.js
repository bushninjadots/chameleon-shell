.pragma library

// PointerInkLogic — the pointer's ink wake over bars and panels (PointerInkLayer draws it on one Canvas): pure spawn /
// step / paint, deterministic with a seed. Grains are SideInkLogic's: 1.4-3 px squares of Theme.text through an alpha
// ramp, about a third laced with the Matugen prism accent (picked from the grain's index and a0, so a seed replays).
// A grain is { x, y, vx, vy, age, life, size, a0, prism } in px, px/s and seconds; none lives past 0.45 s.
// Spawns take k, the motion scale (Theme.animMs(1000) / 1000, capped at 1): k = 0 (reduced motion) spawns nothing.

var CAP_SUBTLE = 140    // grains alive at once per layer, "subtle"
var CAP_LIVELY = 260    // "lively"
var MAX_LIFE = 0.45
var GRAVITY = 26        // px/s²: the dust settles a little as it fades
var DRAG = 0.93         // velocity kept per 1/60 s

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
function scale(k) { return k === undefined || k === null ? 1 : Math.min(1, Math.max(0, Number(k) || 0)) }
function capFor(mode) { return mode === "lively" ? CAP_LIVELY : CAP_SUBTLE }

// one grain: size and starting alpha from the mode's range; every third-ish grain (by index and a0) is a prism spark
function grain(r, i, x, y, vx, vy, life, lively) {
    var sz = lively ? 1.7 + r() * 1.3 : 1.4 + r() * 0.9
    var a = lively ? 0.65 + r() * 0.30 : 0.45 + r() * 0.27
    return { x: x, y: y, vx: vx, vy: vy, age: 0, life: Math.min(MAX_LIFE, life), size: sz, a0: a,
             prism: (i + Math.floor(a * 100)) % 3 === 0 }
}

// the wake behind a moving pointer at (x, y) with velocity (vx, vy) px/s. opts { mode: "subtle" | "lively", barMode }:
// subtle sheds 2-3 delicate grains, lively 4-6 richer ones with a wider curl; barMode flattens the vertical spread so
// the dust stays crisp inside a 24-36 px bar
function spawnWake(x, y, vx, vy, opts, seed, k) {
    k = scale(k)
    if (k === 0) return []
    var lively = !!opts && opts.mode === "lively", bar = !!opts && !!opts.barMode, vert = bar && !!opts.vertical
    var r = rng(seed), n = lively ? 4 + Math.floor(r() * 3) : 2 + Math.floor(r() * 2)
    var sp = Math.hypot(vx, vy) || 1, ux = vx / sp, uy = vy / sp
    var curl = lively ? 52 : 30, jitter = bar ? 1.6 : (lively ? 5 : 3.5)
    var hScale = vert ? 0.3 : 1, vScale = (bar && !vert) ? 0.3 : 1
    var trail = Math.min(sp, 900) * (lively ? 0.16 : 0.11)
    var out = []
    for (var i = 0; i < n; i++) {
        var side = (r() - 0.5) * 2 * curl
        var gx = (-ux * trail + -uy * side + (r() - 0.5) * 12) * hScale
        var gy = (-uy * trail + ux * side + (r() - 0.5) * 12) * vScale
        out.push(grain(r, i, x + (r() - 0.5) * 2 * jitter * hScale, y + (r() - 0.5) * 2 * jitter * vScale, gx, gy,
                       (0.22 + r() * 0.2) * k, lively))
    }
    return out
}

// a click micro-burst: n grains (≤ 40) puffing out of (x, y)
function spawnBurst(x, y, n, seed, k) {
    k = scale(k)
    n = k === 0 || !(n > 0) ? 0 : Math.min(40, Math.floor(n))
    var r = rng(seed), out = []
    for (var i = 0; i < n; i++) {
        var ang = (i / Math.max(1, n)) * Math.PI * 2 + (r() - 0.5) * 0.9, s = 40 + r() * 110
        out.push(grain(r, i, x + (r() - 0.5) * 3, y + (r() - 0.5) * 3, Math.cos(ang) * s, Math.sin(ang) * s * 0.6,
                       (0.2 + r() * 0.22) * k, true))
    }
    return out
}

// add fresh grains; over the cap the oldest go (in place: the same array comes back)
function merge(ps, fresh, cap) {
    var out = ps || [], c = cap > 0 ? cap : CAP_SUBTLE
    for (var i = 0; i < fresh.length; i++) out.push(fresh[i])
    if (out.length > c) out.splice(0, out.length - c)
    return out
}

// advance every grain by dt seconds; the dead are dropped (in place)
function step(ps, dt) {
    if (!ps) return []
    var w = 0, keep = Math.pow(DRAG, dt * 60)
    for (var i = 0; i < ps.length; i++) {
        var p = ps[i]
        p.age += dt
        if (p.age >= p.life) continue
        p.vx *= keep
        p.vy = p.vy * keep + GRAVITY * dt
        p.x += p.vx * dt
        p.y += p.vy * dt
        ps[w++] = p
    }
    ps.length = w
    return ps
}

// the grain's opacity now: full at birth, gone at the end of its life
function alpha(p) {
    var u = Math.min(1, Math.max(0, p.age / p.life))
    return p.a0 * Math.pow(1 - u, 1.5)
}

// draw every grain: ramp[i] / prismRamp[i] is the ink or Matugen accent colour at alpha i / 100
function paint(c, ps, ramp, prismRamp) {
    if (!ps) return
    for (var i = 0; i < ps.length; i++) {
        var p = ps[i], a = Math.round(alpha(p) * 100)
        if (a <= 0) continue
        var pal = (prismRamp && p.prism) ? prismRamp : ramp
        var col = pal[a > 100 ? 100 : a]
        var sp = Math.hypot(p.vx, p.vy)
        if (sp > 95) {
            var ux = p.vx / sp, uy = p.vy / sp, len = Math.min(7.5, sp * 0.028) + p.size * 0.6
            c.strokeStyle = col; c.lineWidth = Math.max(1, p.size * 0.82); c.lineCap = "round"
            c.beginPath(); c.moveTo(p.x - ux * len * 0.5, p.y - uy * len * 0.5); c.lineTo(p.x + ux * len * 0.5, p.y + uy * len * 0.5); c.stroke()
        } else {
            c.fillStyle = col
            c.fillRect(p.x - p.size / 2, p.y - p.size / 2, p.size, p.size)
        }
    }
}
