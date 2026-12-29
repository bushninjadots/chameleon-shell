.pragma library

// Skull — pure helpers for the Skull look (SkullLook.qml): where things lie, how the skull, the jaw and the sound line move,
// and its three colours. Units: the skull is 400 of them wide; the middle of its head lies at 0, 0; y goes down.
// Checked by tools/visuals-check.mjs.

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }
function mix(a, b, t) { return a + (b - a) * t }
var LAMP = 152                                   // the lamp in the mouth: where the sound line begins
var TEETH = 131                                  // the lower teeth, with the mouth shut

// ── the screen ── on a wide one the rings lie round the skull; on a tall one it hangs like a poster
function place(w, h) {
    var as = h / Math.max(1, w), wide = clamp((1.75 - as) / 0.7, 0, 1), tall = Math.max(1080 * as, 1500)
    var hang = mix(clamp(tall - 1290, 380, 1100), 400, wide), high = mix(tall, 1330, wide)
    return { wide: wide, high: high, broad: high / as, hang: hang, middle: mix(high / 2 - 690, 78, wide), ring: mix(335, 425, wide), ringY: mix(-300, -115, wide) }
}

// ── what moves ── jaw: how far it hangs, 0 shut .. 1; x, y: where the head looks, -1..1; pluck: how the line swings
function rest() {
    return { t: 0, jaw: 0, jawV: 0, swing: 0, swingV: 0, x: 0, y: 0, xV: 0, yV: 0, nod: 0, nodV: 0, scream: 0, wave: 9, waveX: 0, waveY: 0, peak: 0.12, level: 0,
             pluck: [0, 0, 0, 0], pluckV: [0, 0, 0, 0], past: [0, 0, 0, 0, 0, 0, 0, 0], pastT: 0, held: false, grip: 0, px: 0, py: 0, seen: 99 }
}
// p: { x, y, down, on } in units, or null; m: place()
function step(was, heard, p, m, dt, calm) {
    var s = Object.assign({}, was), k = calm ? 0.4 : 1, on = !!(p && p.on), hit = heard.beat === 0
    dt = clamp(dt, 0.001, 0.05)
    s.t = (was.t + dt) % 3600
    s.peak = Math.max(heard.loud, was.peak * Math.exp(-dt / 14), 0.05)
    s.level = mix(was.level, clamp(heard.loud / s.peak, 0, 1), Math.min(1, dt * 12))
    var moved = on && was.seen < 90 ? { x: p.x - was.px, y: p.y - was.py } : { x: 0, y: 0 }
    s.seen = on ? (Math.abs(p.x - was.px) + Math.abs(p.y - was.py) > 0.5 || p.down ? 0 : Math.min(99, was.seen + dt)) : 99
    if (on) { s.px = p.x; s.py = p.y }

    // the pointer takes hold of the jaw, or makes it scream
    var teeth = TEETH + m.hang * was.jaw
    if (on && p.down && !p.was) {              // was: it was down before
        if (was.jaw > 0.05 && Math.abs(p.x - was.swing) < 200 && p.y > teeth - 70 && p.y < teeth + 150) { s.held = true; s.grip = teeth - p.y }
        else { s.scream = 1; s.wave = 0; s.waveX = p.x; s.waveY = p.y }
    } else if (was.held && !(on && p.down)) { s.held = false; s.scream = Math.max(s.scream, 0.5); s.wave = 0; s.waveX = 0; s.waveY = LAMP }

    // shut in silence, lower the louder it is, dropped by every beat
    var want = heard.loud < 0.004 ? 0 : 0.34 + 0.5 * s.level + 0.12 * heard.low + 0.5 * s.scream
    if (hit) { s.jawV += 2.2 * k; s.nodV -= 1.5 * k }
    if (s.held) {
        var to = clamp((p.y + s.grip - TEETH) / m.hang, 0, 1.06)
        s.jawV = (to - was.jaw) / Math.max(dt, 0.008) * 0.3
        s.jaw = mix(was.jaw, to, 1 - Math.exp(-dt * 30))
        s.swingV += (p.x - was.swing) * 90 * dt
    } else { s.jawV += ((want - was.jaw) * 70 - s.jawV * 8) * dt; s.jaw = was.jaw + s.jawV * dt }
    if (s.jaw < 0) { s.jaw = 0; s.jawV = Math.abs(s.jawV) * 0.2 }
    if (s.jaw > 1.06) { s.jaw = 1.06; s.jawV = 0 }
    s.swingV += (-was.swing * 38 - s.swingV * 2.6) * dt
    s.swing = clamp(was.swing + s.swingV * dt, -170, 170)

    // the head follows the pointer; when that rests, it looks about by itself
    var follow = on && s.seen < 7
    var tx = follow ? clamp(p.x / 560, -1, 1) : 0.42 * Math.sin(s.t * 0.43) + 0.2 * Math.sin(s.t * 0.19), ty = follow ? clamp(p.y / 480, -1, 1) : 0.3 * Math.sin(s.t * 0.31)
    s.xV += ((tx - was.x) * 46 - s.xV * 11) * dt; s.x = was.x + s.xV * dt
    s.yV += ((ty - was.y) * 46 - s.yV * 11) * dt; s.y = was.y + s.yV * dt
    s.nodV += (-was.nod * 150 - s.nodV * 13) * dt; s.nod = was.nod + s.nodV * dt
    s.scream *= Math.exp(-dt * 2.6)
    s.wave = Math.min(9, s.wave + dt)

    // the line is a string: to cross it is to pluck it. Its four slowest tones
    var len = teeth - LAMP, at = on && !s.held && len > 60 ? (p.y - LAMP) / len : -1, x = at > 0 && at < 1 ? line(was, at) : 0
    var pulled = at > 0 && at < 1 && was.seen < 90 && (was.px - x) * (p.x - x) <= 0 && Math.abs(moved.x) > 1 ? clamp(moved.x / dt, -3800, 3800) * 0.42 * k : 0
    s.pluck = was.pluck.slice(); s.pluckV = was.pluckV.slice()
    for (var i = 0; i < 4; i++) {
        var w = 21 * (i + 1)                     // exactly, so it stays steady at any frame time
        var a = s.pluck[i], v = s.pluckV[i] + pulled * Math.sin(Math.PI * (i + 1) * at) / (1 + 0.5 * i), co = Math.cos(w * dt), si = Math.sin(w * dt), d = Math.exp(-dt * (2.2 + i))
        s.pluck[i] = clamp((a * co + v / w * si) * d, -260, 260); s.pluckV[i] = (v * co - a * w * si) * d
    }
    // the bass of the last half second, for the rings: it travels outward
    s.pastT = was.pastT + dt; s.past = was.past.slice()
    if (s.pastT >= 0.065) { s.pastT = Math.min(0.064, s.pastT - 0.065); s.past.unshift(heard.low * k); s.past.pop() } else s.past[0] = Math.max(s.past[0], heard.low * k)
    return s
}
// how far the string is out, at t: 0 the lamp .. 1 the jaw
function line(s, t) { var x = s.swing * t * t; for (var i = 0; i < 4; i++) x += s.pluck[i] * Math.sin(Math.PI * (i + 1) * t); return x }

// ── how the parts are turned ──
function pose(s) { return { pitch: -s.y * 0.20 - s.nod * 0.5 - s.scream * 0.10, yaw: s.x * 0.28, roll: s.x * 0.03 } }
// where a point of the skull (x, y, and z towards you) lies once it has turned: the same as visuals-skull-bone.vert
function turned(q, r) {
    var c = Math.cos, n = Math.sin
    var x1 = q.x * c(r.yaw) + q.z * n(r.yaw), z1 = q.z * c(r.yaw) - q.x * n(r.yaw), y1 = q.y * c(r.pitch) - z1 * n(r.pitch), z2 = q.y * n(r.pitch) + z1 * c(r.pitch), f = 1500 / (1500 - z2)
    return { x: (x1 * c(r.roll) - y1 * n(r.roll)) * f, y: (x1 * n(r.roll) + y1 * c(r.roll)) * f }
}

// ── colour ── a poster in the wallpaper's inks: the first is the ground, the light is the second made pale (the third, if that lies
// too near the ground), and the bone is a dark grey with a touch of the third. The ground gives way until the light stands out.
// A yellow ground would turn to mud on the way: then the next ink is the ground, and the yellow is the light.
function rgb(h, s, l) {
    var f = function (n) { var k = (n + h * 12) % 12; return l - s * Math.min(l, 1 - l) * Math.max(-1, Math.min(k - 3, 9 - k, 1)) }
    return [f(0), f(8), f(4)]
}
function bright(c) { var u = c.map(function (v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }); return 0.2126 * u[0] + 0.7152 * u[1] + 0.0722 * u[2] }
function contrast(a, b) { var x = bright(a), y = bright(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05) }
function apart(a, b) { var d = Math.abs(a - b) % 1; return Math.min(d, 1 - d) }
function poster(a, b, c) {
    var far = b.s >= 0.12 && apart(a.h, b.h) >= 0.09 || c.s < 0.12 || apart(a.h, c.h) < apart(a.h, b.h) ? b : c
    var light = rgb(far.h, far.s < 0.12 ? far.s : 1, 0.77), l = 0.53, s = a.s < 0.12 ? a.s : clamp(a.s * 1.08, 0.55, 0.92)
    while (l > 0.16 && contrast(rgb(a.h, s, l), light) < 3) l -= 0.01
    return { ground: rgb(a.h, s, l), bone: rgb(c.h, Math.min(c.s, 0.16), 0.56), light: light, l: l }
}
// each { h, s, l }. keep: the first stays the ground (all colours, that go round all the time)
function colours(a, b, c, keep) {
    var one = poster(a, b, c)
    if (keep || a.s < 0.12 || one.l >= 0.34) return one
    var two = poster(c, a, b), three = poster(b, a, c)
    return two.l >= 0.34 && c.s >= 0.12 ? two : three.l >= 0.34 && b.s >= 0.12 ? three : one
}
function glide(was, to, dt) {
    if (!was) return to
    var k = 1 - Math.exp(-dt * 5), go = function (a, b) { return a.map(function (v, i) { return mix(v, b[i], k) }) }
    return { ground: go(was.ground, to.ground), bone: go(was.bone, to.bone), light: go(was.light, to.light) }
}
