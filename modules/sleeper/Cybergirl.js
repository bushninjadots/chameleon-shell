.pragma library
// Cybergirl — what the smoking girl is doing: how far she has gathered, which second of her loop it is, and where the pointer
// has loosened and pushed her grains and her smoke. Pure: no Qt, so tools/cybergirl-check.mjs can run it.
// CybergirlFigure.qml steps it; how she moves within the loop is in components/shaders/cybergirl.glsl.

var LOOP = 18, REST = 17.2         // s: one cigarette's worth; from REST on she may sink back into ash
var COLS = 48, ROWS = 27           // the grid of loosened and pushed grains, over the whole screen
var PUSH = 90                      // px: the furthest a grain is pushed
var MESH = 8000                    // grains in one mesh (components/shaders/grain.glsl allows 10922)
var SMOKE = 60000
var FRAME = 1 / 60                 // s between two pictures of her at most
var AROUND = 520, ABOVE = 900      // picture px: how far beside her middle and above the bottom edge she feels the pointer
var WIDTH = 1080, HEIGHT = 1320, TALL = 840      // the picture: its width, her bottom edge, and how much of its height she takes
// grains of each part in the file, in the order they are drawn: body and head, sleeve, forearm, hand, cigarette
var PARTS = [165000, 5457, 5238, 14659, 15000]

function clamp(v, a, b) { return v < a ? a : v > b ? b : v }
function ss(a, b, v) { var t = clamp((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t) }
function scale(w, h) { return Math.min(h * 0.42 / TALL, w * 0.68 / 1000) }      // of the screen's height, and of its width on an upright one
// how many of her grains a screen needs: a small one has no pixels for all of them. part: 0.5 with light ink
function share(k, part) { return clamp(Math.pow(k / 0.8, 2), 0.5, 1) * (part || 1) }

function split(out, first, n, s) { for (var i = 0; i < n; i += MESH) out.push({ first: first + i, count: Math.min(MESH, n - i), share: s }) }
// every part of the file is shuffled, so its first grains alone still draw all of it
function meshes(s) {
    var body = [], arm = [], at = 0
    for (var p = 0; p < PARTS.length; p++) { split(p ? arm : body, at, Math.ceil(PARTS[p] * s), s); at += PARTS[p] }
    return { body: body, arm: arm }
}
// what hides the grains behind her raised arm: sleeve, forearm and hand, half the grains twice the size
function covers(s) {
    var out = [], at = PARTS[0]
    for (var p = 1; p < 4; p++) { split(out, at, Math.ceil(PARTS[p] * s / 2), s / 2); at += PARTS[p] }
    return out
}
function smoke(part) { var out = []; split(out, 0, Math.round(SMOKE * (part || 1)), part || 1); return out }

function make(seed) {
    var f = []
    for (var i = 0; i < COLS * ROWS * 3; i++) f.push(0)
    return { time: (seed || 0) % 20, form: 0, awake: 0, up: false, cyc: 0, since: 0, gone: 0, want: 0, field: f, torn: 0 }
}
function wake(s, secs) { s.awake = Math.max(s.awake, secs || 4) }

// the pointer went from (x0, y0) to (x1, y1) on a w x h screen. k: scale(); on: the way crossed her
function touch(s, x0, y0, x1, y1, w, h, k, on) {
    var dx = x1 - x0, dy = y1 - y0, l = Math.hypot(dx, dy)
    if (l < 0.5 || l > 4000) return
    var r = Math.max(38, 74 * k), n = Math.ceil(l / (r * 0.4)), a = Math.min(1, l / 16) / Math.sqrt(n), m = Math.min(l, 60) / l, cw = w / COLS, ch = h / ROWS, f = s.field
    for (var t = 1; t <= n; t++) {
        var x = x0 + dx * t / n, y = y0 + dy * t / n
        var i1 = Math.min(COLS, Math.ceil((x + 2 * r) / cw)), j1 = Math.min(ROWS, Math.ceil((y + 2 * r) / ch))
        for (var j = Math.max(0, Math.floor((y - 2 * r) / ch)); j < j1; j++) for (var i = Math.max(0, Math.floor((x - 2 * r) / cw)); i < i1; i++) {
            var u = (i + 0.5) * cw - x, v = (j + 0.5) * ch - y, g = Math.exp(-(u * u + v * v) / r / r) * a, o = (j * COLS + i) * 3
            f[o] = Math.min(1, f[o] + g * 0.55)
            f[o + 1] = clamp(f[o + 1] + g * (dx * m * 0.9 + u * 0.10), -PUSH, PUSH)
            f[o + 2] = clamp(f[o + 2] + g * (dy * m * 0.9 + v * 0.10), -PUSH, PUSH)
            s.torn = 1
        }
    }
    if (on && s.form > 0.5) s.want = Math.min(1, s.want + l / (3600 * k + 900))       // keep moving and all of her comes apart
}
function heal(s, dt) {
    if (!s.torn) return
    var f = s.field, a = Math.exp(-dt / 1.15), b = Math.exp(-dt / 1.3), most = 0
    for (var i = 0; i < f.length; i += 3) {
        f[i] *= a; f[i + 1] *= b; f[i + 2] *= b
        most = Math.max(most, f[i], Math.abs(f[i + 1]) / PUSH, Math.abs(f[i + 2]) / PUSH)
    }
    s.torn = most < 0.006 ? 0 : most
    if (!s.torn) for (var k = 0; k < f.length; k++) f[k] = 0
}
// dt in seconds; stay: she never sinks back. Returns true while anything moves: asleep, nothing is drawn.
function step(s, dt, stay, still) {
    if (still) { s.form = 1; s.cyc = 0.6; s.since = 0; s.gone = s.want = 0; if (s.torn) { s.torn = 1e-9; heal(s, 99) } return false }
    s.time += dt
    if (s.time > 7200) s.time -= 7200                  // the shaders count in 32 bits
    heal(s, dt)
    s.want *= Math.exp(-dt / 1.6)
    s.gone = clamp(s.gone + (s.want * 1.15 - s.gone) * (1 - Math.exp(-dt * 3)), 0, 1)
    if (s.gone < 0.0005 && s.want < 0.0005) s.gone = s.want = 0
    s.awake = Math.max(0, s.awake - dt)
    s.up = !!stay || s.awake > 0 || (s.up && s.cyc < REST)          // once she is up she finishes her cigarette
    s.form = clamp(s.form + dt * (s.up ? 0.42 : -0.36), 0, 1)
    if (s.form > 0.86 || (s.form > 0.02 && s.since > 0)) { s.cyc = (s.cyc + dt) % LOOP; s.since = Math.min(1000, s.since + dt) }
    if (s.form <= 0.02) s.cyc = s.since = 0
    return s.form > 0 || s.up || s.torn > 0
}
// the ash along the bottom is only there on her way up or down: at rest there is nothing
function shown(s) { return ss(0.02, 0.35, s.form) }
// one cell of the grid as a colour, 0..1: how loose, and the push with 128 of 255 as none
function cell(f, o) { return [f[o], (128 + Math.round(f[o + 1] / PUSH * 127)) / 255, (128 + Math.round(f[o + 2] / PUSH * 127)) / 255] }
