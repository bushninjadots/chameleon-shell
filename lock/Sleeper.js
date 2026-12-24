.pragma library
// Sleeper — what the figure of ash is doing: how far it has gathered, how it holds itself, and where the pointer has loosened
// it. Pure: no Qt, so tools/sleeper-check.mjs can run it. lock/SleeperFigure.qml steps it, sleeper-grains.vert draws it.

var COLS = 48, ROWS = 32           // the field of loosened grains
var ASPECT = 1200 / 720            // the figure is this much wider than high
var BLOCK = 16000                  // grains in one block of the file; a mesh draws half of one (components/shaders/grain.glsl)
var DARK = 9                       // the file begins with this many draws of the dark behind him; the light grains follow
var FRAME = 1 / 60                 // s between two pictures of him at most: more is not seen and costs a fast screen twice as much
var INHALE = 2600, EXHALE = 1600   // ms: locking, unlocking

// which draws a figure k px high needs: every part of the file is shuffled, so fewer draws thin him out evenly. All of them would
// put several grains on every pixel of a small figure (and 457000 at 120 Hz are too many for built-in graphics). part: 0.5 with light ink.
function draws(k, total, part) {
    var share = clamp(Math.pow(k / 760, 2), 0.14, 1) * (part || 1), dark = Math.min(total, Math.ceil(DARK * share)), light = Math.ceil(Math.max(0, total - DARK) * share), out = []
    for (var i = 0; i < dark; i++) out.push(i)
    for (var j = 0; j < light; j++) out.push(DARK + j)
    return out
}
// [block, first grain] of every mesh
function meshes(list) {
    var out = []
    for (var i = 0; i < list.length; i++) out.push([list[i], 0], [list[i], BLOCK / 2])
    return out
}
function make(seed) {
    var f = []
    for (var i = 0; i < COLS * ROWS * 2; i++) f.push(0)
    return { t: 0, time: (seed || 0) % 20, form: 0, awake: 0, field: f, torn: 0, lunge: 0, box: { x: 0, y: 0, w: 1, h: 1 } }
}
function clamp(v, a, b) { return v < a ? a : v > b ? b : v }
function mix(a, b, t) { return a + (b - a) * t }
function ss(a, b, v) { var t = clamp((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t) }

// disturbed: he gathers, and stays a while after the last touch
function disturb(s, secs) { s.awake = Math.max(s.awake, s.t + (secs || 2.4)) }
function startle(s) { s.lunge = 1.7 }

// the pointer went from (x0, y0) to (x1, y1): the grains within q px of that line are loosened. A longer way loosens more.
function touch(s, x0, y0, x1, y1, q) {
    var n = Math.hypot(x1 - x0, y1 - y0)
    if (n < 0.5 || n > 4000) return
    var m = Math.ceil(n / 18), a = Math.min(1, n / m / 20), b = s.box, cw = b.w / COLS, ch = b.h / ROWS
    for (var k = 1; k <= m; k++) {
        var x = x0 + (x1 - x0) * k / m - b.x, y = y0 + (y1 - y0) * k / m - b.y
        var i1 = Math.min(COLS, Math.ceil((x + 2 * q) / cw)), j1 = Math.min(ROWS, Math.ceil((y + 2 * q) / ch))
        for (var j = Math.max(0, Math.floor((y - 2 * q) / ch)); j < j1; j++) for (var i = Math.max(0, Math.floor((x - 2 * q) / cw)); i < i1; i++) {
            var dx = (i + 0.5) * cw - x, dy = (j + 0.5) * ch - y, o = (j * COLS + i) * 2
            s.field[o] = Math.min(1.15, s.field[o] + Math.exp(-(dx * dx + dy * dy) / q / q) * a * 0.22)
            s.torn = 1
        }
    }
}
function loose(s, x, y) {
    var i = Math.floor((x - s.box.x) / s.box.w * COLS), j = Math.floor((y - s.box.y) / s.box.h * ROWS)
    return i < 0 || j < 0 || i >= COLS || j >= ROWS ? 0 : s.field[(j * COLS + i) * 2 + 1]
}
// loosened grains follow the pointer's mark slowly, then settle back
function heal(s, dt) {
    if (!s.torn) return
    var f = s.field, a = Math.exp(-dt * 0.8), up = 1 - Math.exp(-dt * 6), dn = 1 - Math.exp(-dt * 2.8), most = 0
    for (var i = 0; i < f.length; i += 2) {
        if (f[i] === 0 && f[i + 1] === 0) continue
        f[i] *= a
        var d = Math.min(1, f[i]) - f[i + 1]
        f[i + 1] += d * (d > 0 ? up : dn)
        if (f[i] < 0.004 && f[i + 1] < 0.004) f[i] = f[i + 1] = 0
        most = Math.max(most, f[i], f[i + 1])
    }
    s.torn = most < 0.012 ? 0 : most
    if (!s.torn) for (var k = 0; k < f.length; k++) f[k] = 0
    if (s.torn > 0.2 && s.t < s.awake) s.awake = Math.max(s.awake, s.t + 1.6)      // he is whole again before he sinks back
}
// dt in seconds; goal: how far he should have gathered when nothing disturbs him; fast: for the lock's big moments.
// Returns true while anything moves: asleep, nothing is drawn.
function step(s, dt, goal, fast, still) {
    if (still) { s.form = 1; s.torn = 0; s.lunge = 0; return false }
    s.t += dt
    heal(s, dt)
    s.lunge = Math.max(0, s.lunge - dt * 1.4)
    var g = s.lunge > 0.7 || s.t < s.awake ? 1 : goal, d = (g > s.form ? (fast || s.lunge > 0 ? 3.0 : 2.1) : 1.2) * dt
    s.form = Math.abs(g - s.form) <= d ? g : s.form + (g > s.form ? d : -d)
    var moves = s.form > 0.002 || g > 0 || s.torn > 0
    if (moves) s.time += dt
    return moves
}
// how he holds himself. k: his height, (x, y): his centre; mode: "" | "in" | "out" and q 0..1 for the lock's breath
function hold(s, k, x, y, mode, q, locked, still) {
    var wide = 0, jaw = 0, near = 0, u = 1.7 - s.lunge, f = ss(0.66, 1, s.form), t = s.time
    if (mode === "in") { wide = 1; jaw = ss(0.13, 0.24, q) * (1 - ss(0.56, 0.64, q)); near = ss(0.15, 0.45, q) * (1 - ss(0.58, 0.80, q)) }
    if (mode === "out") { wide = 1; jaw = ss(0.02, 0.20, q) * (1 - ss(0.70, 0.84, q)); near = ss(0.02, 0.3, q) * (1 - ss(0.5, 0.9, q)) }
    if (s.lunge > 0) { var e = ss(0, 0.22, u) * (1 - ss(0.8, 1.7, u)); wide = Math.max(wide, e); jaw = Math.max(jaw, e); near = Math.max(near, e * 1.5) }
    var K = k * (1 + 0.18 * near)
    return { k: K, x: x, y: y + k * 0.03 * near + (still ? 0 : Math.sin(t * 0.9) * k * 0.012 * f),
             form: s.form, lid: still ? 0 : ss(0.80, 1, s.form) * (0.7 + 0.3 * wide), jaw: Math.max(jaw, still ? 0 : f * (0.10 + 0.08 * Math.sin(t * 1.1)) * (1 - wide)),
             curl: still ? 0 : f * (0.7 + 0.5 * wide), pitch: mix(0.50, -0.10, Math.max(wide, f * 0.75)), yaw: still ? 0 : Math.sin(t * 0.55) * 0.10 * f,
             light: locked ? mix(0.34, 1.08, wide) : 0.86, shed: still ? 0 : 1 }
}
// the ash along the bottom is only there on his way up or down: at rest there is nothing
function shown(h) { return ss(0.02, 0.35, h.form) }
// at: his own eyes, or those of a figure made from another picture (tools/sleeper-figure.py), 0..1 across it
var EYES = [[0.4296, 0.4532], [0.5770, 0.4509]]
function eye(h, right, at) { var e = (at && at.length === 2 ? at : EYES)[right ? 1 : 0]; return { x: h.x + h.k * ((e[0] - 0.5) * ASPECT + h.yaw * 0.019), y: h.y + h.k * (e[1] - 0.5 + h.pitch * 0.010) } }
// where the desktop goes in. at: undefined for himself; another figure has it below its eyes, or in the middle without eyes
function mouth(h, at) {
    if (!at) return { x: h.x, y: h.y + h.k * 0.275 }
    if (at.length !== 2) return { x: h.x, y: h.y }
    var x = (at[0][0] + at[1][0]) / 2, y = (at[0][1] + at[1][1]) / 2
    return { x: h.x + h.k * (x - 0.5) * ASPECT, y: h.y + h.k * (Math.min(0.96, y + Math.abs(at[1][0] - at[0][0]) * ASPECT * 1.1) - 0.5) }
}
// the line beside the picture: a figure's id and its eyes. Anything else (the installer writes the time) is the Sleeper himself
function worn(text) {
    var j = null
    try { j = JSON.parse(text) } catch (e) {}
    if (!j || typeof j.id !== "string" || j.id === "original" || !/^[a-z0-9][a-z0-9-]{0,47}$/.test(j.id)) return { id: "", eyes: undefined }
    var ok = Array.isArray(j.eyes) && j.eyes.length === 2 && j.eyes.every(function (e) { return Array.isArray(e) && e.length === 2 && e.every(function (v) { return typeof v === "number" && v >= 0 && v <= 1 }) })
    return { id: j.id, eyes: ok ? j.eyes : [] }
}
// a colour of the wallpaper at full light, for the shaders: he glows, so a dark one is lifted and keeps its hue. c: { r, g, b } or
// nothing, which leaves him pale (the last number is how much of the colour he takes)
function tone(c) {
    var m = c ? Math.max(c.r, c.g, c.b) : 0
    return m > 0.02 ? [c.r / m, c.g / m, c.b / m, 1] : [1, 1, 1, 0]
}
// how far he has gathered during a breath
function breathGoal(mode, q) { return q < (mode === "in" ? 0.56 : 0.66) ? 1 : 0 }
