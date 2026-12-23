.pragma library
// HelixMath — Inkhelix, the DNA helix visualiser (modules/widgets/vis/VisHelixFace.qml): how it fits its widget, and one
// step of what the sound does to it. Pure: loads in node vm (tools/helix-check.mjs).

var ANGLES = ["auto", "up", "tilt", "across"]
var INKS = ["four", "theme"]
var TURNS = 2.6         // as in components/shaders/helix.vert
var STEPS = 32

function clamp(x, a, b) { return Math.max(a, Math.min(b, x)) }
function angleOf(saved, w, h) {
    if (ANGLES.indexOf(saved) > 0) return saved
    return w < h * 1.1 ? "up" : w > h * 3.4 ? "across" : "tilt"
}
// { x, y, dx, dy, len, rad }: centre, direction (low notes first), length along the axis and radius, px
function fit(w, h, saved) {
    var a = angleOf(saved, w, h), th = 0, len, r
    if (a === "up") { th = -Math.PI / 2; r = Math.min(w * 0.3, h * 0.24); len = Math.max(h * 1.1, r * 4.2 * TURNS) }
    else if (a === "across") { r = Math.min(h * 0.34, w * 0.14); len = Math.max(w * 1.05, r * 4 * TURNS) }
    else {
        th = -Math.atan2(h * 0.5, w); len = Math.sqrt(w * w + h * h * 0.25) * 1.12
        r = Math.min(h * 0.27, len / TURNS / 3.7)
        if (r < h * 0.13) { r = h * 0.16; len = Math.max(len, r * 4.2 * TURNS) }
    }
    return { x: w / 2, y: h / 2, dx: Math.cos(th), dy: Math.sin(th), len: len, rad: r }
}

function rest() {
    var z = []
    for (var i = 0; i < STEPS; i++) z.push(0)
    return { bands: z, beats: z.slice(), k: 0, bass: 0, slow: 0, mid: 0, treble: 0, energy: 0, speed: 0, spin: 0.5, spin2: 0.4, time: 0, form: 0 }
}
function mean(a, from, to) { var s = 0; for (var i = from; i < to; i++) s += a[i]; return s / (to - from) }
function ease(dt, rate) { return 1 - Math.exp(-dt * rate) }
var TAU = Math.PI * 2

// one step of dt seconds. levels: the shell's 32 bands, 0..1; o: { on, react, turn, held (px dragged / radius) }
function step(s, dt, levels, o) {
    var n = { bands: [], beats: s.beats, k: s.k }, i
    for (i = 0; i < 32; i++) {
        var want = o.on ? clamp((Number(levels[i]) || 0) * o.react, 0, 1.3) : 0
        n.bands.push(s.bands[i] + (want - s.bands[i]) * ease(dt, want > s.bands[i] ? 38 : 7))
    }
    var low = mean(n.bands, 0, 5)
    n.slow = s.slow + (low - s.slow) * ease(dt, 1.6)
    n.bass = clamp((low - n.slow * 0.75) * 1.9, 0, 1.1)
    n.mid = s.mid + (clamp(mean(n.bands, 9, 21) * 2.1, 0, 1) - s.mid) * ease(dt, 6)
    n.treble = clamp(mean(n.bands, 23, 32) * 1.5, 0, 1.2)
    n.energy = mean(n.bands, 0, 32)
    n.k += dt * 21
    while (n.k >= 1) { n.k -= 1; n.beats = [n.bass].concat(n.beats.slice(0, STEPS - 1)) }
    if (n.bass > n.beats[0]) { n.beats = n.beats.slice(); n.beats[0] = n.bass }
    n.form = clamp(s.form + (o.on ? dt / 1.7 : -dt / 2.2), 0, 1)
    n.speed = s.speed + (((0.22 + n.energy * 0.9 + n.bass * 0.55) * (o.on ? 1 : 0.15)) * o.turn - s.speed) * ease(dt, 3)
    var by = o.held !== undefined ? o.held : n.speed * dt
    if (o.held !== undefined) n.speed = clamp(s.speed * 0.6 + by / Math.max(0.008, dt) * 0.4, -14, 14)
    n.spin = (s.spin + by) % TAU
    n.spin2 = (s.spin2 + by * 0.8) % TAU
    n.time = (s.time + dt) % 3600
    return n
}
