// KoiMath — the small maths, the koi body, its markings and the cat paw's keyframes.
// Ported from ASCII Koi by pursurer — https://github.com/pursurer/ascii-koi (MIT licence, see LICENSE-ascii-koi beside
// this file). Technique informed by stackedlol/ascii-sharks (MIT). Changes for Chameleon: ES modules run in a WorkerScript,
// a glyph atlas on QML Context2D, Theme colours, no clock/title.
// Pure; shared by the worker and the main thread. tools/pen-wall-check.mjs imports it in node.

// The body runs inside one closure: QML's JS engine reaches a module's own top-level var / function names by a slow
// lookup (measured ~10x a closure local in the worker), so everything is a closure local and only the API is exported.
const koiMath = (function () {
"use strict"
function clamp(v, a, b) { return v < a ? a : v > b ? b : v }
function sstep(a, b, x) { var k = clamp((x - a) / (b - a), 0, 1); return k * k * (3 - 2 * k) }
function lerp(a, b, e) { return a + (b - a) * e }
function h2(a, b) {
    var x = Math.imul(a | 0, 0x27d4eb2d) ^ Math.imul(b | 0, 0x165667b1)
    x = Math.imul(x ^ (x >>> 15), 0x85ebca6b); x ^= x >>> 13; x = Math.imul(x, 0xc2b2ae35)
    return ((x ^ (x >>> 16)) >>> 0) / 4294967296
}
function noise(x, y, seed) {
    var xi = Math.floor(x), yi = Math.floor(y), u = sstep(0, 1, x - xi), v = sstep(0, 1, y - yi), sx = xi + seed * 131
    var a = h2(sx, yi), b = h2(sx + 1, yi), c = h2(sx, yi + 1), d = h2(sx + 1, yi + 1)
    return lerp(lerp(a, b, u), lerp(c, d, u), v)
}
// a 128x128 lattice of h2 values per noise seed, wrapping: the caustic net samples it thousands of times a frame
var LAT = 128
var lattices = {}
function lattice(seed) {
    var t = lattices[seed]
    if (t) return t
    t = new Float32Array(LAT * LAT)
    for (var y = 0; y < LAT; y++) for (var x = 0; x < LAT; x++) t[y * LAT + x] = h2(x + seed * 131, y)
    lattices[seed] = t
    return t
}
function fastNoise(t, x, y) {
    var xi = Math.floor(x), yi = Math.floor(y), fx = x - xi, fy = y - yi
    var u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy)
    var x0 = xi & 127, y0 = (yi & 127) * LAT, x1 = (xi + 1) & 127, y1 = ((yi + 1) & 127) * LAT
    var a = t[y0 + x0], b = t[y0 + x1], c = t[y1 + x0], d = t[y1 + x1]
    var top = a + (b - a) * u
    return top + (c + (d - c) * u - top) * v
}
// Caustics: two drifting noise fields; where they meet, light gathers in a thin moving net, as on a pool floor
function caus(x, y, t) {
    var A = lattice(7), B = lattice(11)
    return 1 - Math.min(1, Math.abs(fastNoise(A, x / 46 + t * 0.21, y / 46 - t * 0.13) - fastNoise(B, x / 39 - t * 0.17, y / 52 + t * 0.19)) * 5.5)
}

// deterministic randomness from a string (FNV-1a seeded), so the pond looks the same on every load
function seeded(str) {
    var h = 2166136261
    for (var i = 0; i < str.length; i++) h = Math.imul(h ^ str.charCodeAt(i), 16777619)
    return function () {
        h = Math.imul(h ^ (h >>> 15), 2246822507); h = Math.imul(h ^ (h >>> 13), 3266489909)
        return ((h ^= h >>> 16) >>> 0) / 4294967296
    }
}

// colours are [r, g, b] in 0..255; pack() folds one into an int, so a cell buffer can hold it
function mixC(a, b, k) { return [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k] }
function mul(c, k) { return [c[0] * k, c[1] * k, c[2] * k] }
function pack(c) { return (clamp(c[0] | 0, 0, 255) << 16) | (clamp(c[1] | 0, 0, 255) << 8) | clamp(c[2] | 0, 0, 255) }
var cssCache = {}
function css(n) {
    var s = cssCache[n]
    if (s === undefined) { s = "rgb(" + (n >> 16) + "," + ((n >> 8) & 255) + "," + (n & 255) + ")"; cssCache[n] = s }
    return s
}
// [h (deg), s, l] -> [r, g, b]
function hsl(v) {
    var h = (((v[0] % 360) + 360) % 360) / 360, s = clamp(v[1], 0, 1), l = clamp(v[2], 0, 1)
    if (s === 0) return [l * 255, l * 255, l * 255]
    var q = l < 0.5 ? l * (1 + s) : l + s - l * s, p = 2 * l - q
    function ch(t) {
        if (t < 0) t += 1
        if (t > 1) t -= 1
        return t < 1 / 6 ? p + (q - p) * 6 * t : t < 0.5 ? q : t < 2 / 3 ? p + (q - p) * (2 / 3 - t) * 6 : p
    }
    return [ch(h + 1 / 3) * 255, ch(h) * 255, ch(h - 1 / 3) * 255]
}

// ── koi body, as fractions of length: s runs from snout (0) to tail tip (1) ──
var BODY_END = 0.76
function halfWExact(s) {
    return s < 0.1 ? 0.118 * Math.pow(Math.sin(s / 0.1 * Math.PI / 2), 0.6)
        : s < 0.3 ? 0.118 + 0.02 * sstep(0.1, 0.3, s)
        : 0.03 + 0.108 * (1 - sstep(0.3, BODY_END, s))
}
function tailWExact(s) { return 0.028 + 0.165 * Math.pow(sstep(0.72, 1, s), 0.85) }
// both as 1024-step tables: classify() runs thousands of times a frame
var HW = new Float32Array(1026), TW = new Float32Array(1026)
for (var hwi = 0; hwi <= 1025; hwi++) { HW[hwi] = halfWExact(Math.min(1, hwi / 1024)); TW[hwi] = tailWExact(Math.min(1, hwi / 1024)) }
function halfW(s) { return HW[s <= 0 ? 0 : s >= 1 ? 1024 : (s * 1024 + 0.5) | 0] }
function tailW(s) { return TW[s <= 0 ? 0 : s >= 1 ? 1024 : (s * 1024 + 0.5) | 0] }
// the last classify() result: kind 0 none, 1 body, 2 fin, 3 eye, 4 ridge, 5 barbel
var hit = { kind: 0, across: 0, rs: 1, ra: 0 }
// fin: an ellipse leaning back from a root on the body's edge
var FIN1_RA = 0, FIN2_RA = 0, finAngle = NaN, finCos = 1, finSin = 0, FIN2_COS = Math.cos(0.75), FIN2_SIN = Math.sin(0.75)
function fin(s, a, ra, ca, sa, reach, width) {
    var ds = s - (ra === FIN1_RA ? 0.2 : 0.47), da = a - ra
    var along = ds * ca + da * sa - reach, perp = -ds * sa + da * ca
    if ((along / reach) * (along / reach) + (perp / width) * (perp / width) > 1) return false
    hit.kind = 2; hit.rs = ds; hit.ra = da
    return true
}
function classify(s, a, past, flare, ahead, lateral) {
    hit.kind = 0; hit.across = 1; hit.rs = 1; hit.ra = 0
    if (ahead > 0) {
        if (ahead < 0.05 && Math.abs(lateral - (0.042 + ahead * 0.75)) < 0.015) { hit.kind = 5; return true }
        return false
    }
    var w = halfW(s)
    if (s <= BODY_END && a <= w) {
        hit.across = a / w
        hit.kind = s > 0.056 && s < 0.084 && hit.across > 0.5 && hit.across < 0.78 ? 3 : s > 0.3 && s < 0.6 && hit.across < 0.13 ? 4 : 1
        return true
    }
    if (s > 0.7 && past <= 0) {
        var tw = tailW(s) * flare
        if (a <= tw && s <= 0.88 + 0.12 * (a / tw)) { hit.kind = 2; hit.rs = 1; hit.ra = (a / tw) * 0.8; return true }
    }
    // the pectoral fin leans with the flare: its angle's cos / sin are kept while the flare repeats (every cell of a side)
    var ang = 0.9 + 0.45 * (flare - 1)
    if (ang !== finAngle) { finAngle = ang; finCos = Math.cos(ang); finSin = Math.sin(ang) }
    if (!FIN1_RA) { FIN1_RA = halfW(0.2) * 0.85; FIN2_RA = halfW(0.47) * 0.85 }
    return fin(s, a, FIN1_RA, finCos, finSin, 0.07 * flare, 0.038) || fin(s, a, FIN2_RA, FIN2_COS, FIN2_SIN, 0.038, 0.019)
}

// ── markings: kohaku (red saddles), sanke (plus black spots), tancho (red crown) ──
function markings(variety, seed) {
    function r(j) { return h2(seed, j) }
    if (variety === "tancho") return { red: [{ s: 0.1, v: 0, rs: 0.052, rv: 0.06 }], black: [] }
    var red = [], j
    if (r(1) < 0.85) red.push({ s: 0.09, v: (r(2) - 0.5) * 0.03, rs: 0.05 + r(3) * 0.03, rv: 0.1 })
    // saddles of uneven length step from side to side, white between them and on the flanks
    var n = r(4) < 0.25 ? 3 : 2, GAP = 0.05, w = [], sum = 0
    for (j = 0; j < n; j++) { w.push(0.5 + r(30 + j)); sum += w[j] }
    var unit = (0.45 - GAP * (n - 1)) / sum, at = 0.23
    for (j = 0; j < n; j++) {
        var rs = unit * w[j] / 2
        red.push({ s: at + rs, v: (j % 2 ? 1 : -1) * (0.022 + r(20 + j) * 0.018), rs: rs * 0.95, rv: 0.065 + rs * 0.3 + r(40 + j) * 0.02 })
        at += rs * 2 + GAP
    }
    var black = []
    if (variety === "sanke") for (j = 0; j < 4 + Math.floor(r(50) * 3); j++) black.push({ s: 0.25 + r(60 + j) * 0.42, v: (r(70 + j) - 0.5) * 0.15, rs: 0.021, rv: 0.025 })
    return { red: red, black: black }
}
function inPatch(m, s, vn, wob) { var a = (s - m.s) / m.rs, b = (vn - m.v) / m.rv; return a * a + b * b < 1 + wob }
// 0 white, 1 red, 2 black
function skin(f, s, vn, across) {
    if (across > 0.9 || s > 0.74) return 0
    var wob = (fastNoise(lattice(f.seed), s * 13 + f.seed, vn * 28) - 0.5) * 0.65, j
    for (j = 0; j < f.marks.black.length; j++) if (inPatch(f.marks.black[j], s, vn, wob)) return 2
    for (j = 0; j < f.marks.red.length; j++) if (inPatch(f.marks.red[j], s, vn, wob)) return 1
    return 0
}
// fourteen varieties, then kohaku and sanke in turn (still one tancho)
var VARIETY = ["kohaku", "sanke", "kohaku", "sanke", "kohaku", "sanke", "kohaku", "sanke", "kohaku", "tancho", "sanke", "kohaku", "sanke", "kohaku"]
function varietyOf(i) { return i < VARIETY.length ? VARIETY[i] : (i % 2 ? "sanke" : "kohaku") }

// ── the paw's keyframes [time, value, ease into it]: o eases out, i eases in, l is linear, else both ways ──
function ease(e, u) { return e === "o" ? 1 - Math.pow(1 - u, 2.2) : e === "i" ? Math.pow(u, 2.2) : e === "l" ? u : u * u * (3 - 2 * u) }
function track(a, keys) {
    if (a <= keys[0][0]) return keys[0][1]
    for (var j = 1; j < keys.length; j++) {
        var k1 = keys[j]
        if (a > k1[0]) continue
        var k0 = keys[j - 1], u = (a - k0[0]) / (k1[0] - k0[0])
        return k0[1] + (k1[1] - k0[1]) * ease(k1[2], u)
    }
    return keys[keys.length - 1][1]
}
var DIP = 0.24, PULL = 0.42, FLICK = 0.72, SHAKE = 0.78, END = 1.25, RING_LIFE = 2.6, DROP_LIFE = 1.2
// the whole catch, channel by channel (seconds): in a little past the spot, dip, curl, tug, tug, flick, away
var BACK = [[0, 70], [0.17, -4, "o"], [DIP, 0], [PULL, 0, "l"], [0.52, 13], [0.57, 12], [0.68, 27], [FLICK, 29], [END, 84, "i"]]
var HIGH = [[0, 0.5], [0.17, 0.15, "o"], [DIP, 0, "i"], [FLICK - 0.02, 0, "l"], [0.86, 0.6, "o"], [END, 1.05]]
var SWAY = [[0, 0.06], [0.17, -0.02, "o"], [0.3, 0], [0.52, 0.03], [0.68, -0.03], [FLICK, 0], [END, 0]]
var CURL = [[0, 0], [0.27, 0.05], [0.38, 1, "o"], [0.52, 1, "l"], [0.56, 0.75], [0.6, 1], [FLICK, 1, "l"], [0.95, 0.5], [END, 0.3]]
var SINK = [[0.2, 0], [0.3, 1, "o"], [0.68, 1, "l"], [FLICK + 0.04, 0, "o"]]
var SQUASH = [[0, -0.12], [0.17, -0.18, "l"], [0.22, 0.2, "o"], [0.3, 0], [0.44, 0.12], [0.52, -0.1], [0.58, 0.1], [0.68, -0.12], [FLICK, -0.2], [0.86, 0.05], [END, 0]]
var SEEN = [[0, 0], [0.06, 1, "o"], [1.1, 1, "l"], [END, 0]]
// the leg's radius, the round hand's radius, and where the four toes sit around its tip (radians)
var LEG = 8.4, HAND = 10, TOES = [-1.12, -0.38, 0.38, 1.12]
// fish food: how long a pellet floats before it sinks out of sight, and how long the sinking takes
var FLOAT = 16, SINKING = 2.5
var STEP = 1 / 60
// the most one joint of a koi turns from the one in front of it (radians)
var BEND = 0.42
var N = 10
var RAMP = " .:-=+*#%@"
var DOT = String.fromCharCode(183)       // the middle dot
var DEG = String.fromCharCode(176)       // the degree sign (a bubble about to pop)
var SUB = [0.25, 0.25, 0.75, 0.25, 0.25, 0.75, 0.75, 0.75]
function lineGlyph(dx, dy) { var d = Math.hypot(dx, dy) || 1; return Math.abs(dy) < 0.38 * d ? "-" : Math.abs(dx) < 0.38 * d ? "|" : dx * dy > 0 ? "\\" : "/" }

return { clamp: clamp, sstep: sstep, lerp: lerp, h2: h2, noise: noise, lattice: lattice, fastNoise: fastNoise, caus: caus, seeded: seeded, mixC: mixC, mul: mul, pack: pack, css: css, hsl: hsl, halfW: halfW, tailW: tailW, fin: fin, classify: classify, markings: markings, inPatch: inPatch, skin: skin, varietyOf: varietyOf, ease: ease, track: track, lineGlyph: lineGlyph, LAT: LAT, lattices: lattices, cssCache: cssCache, BODY_END: BODY_END, hit: hit, FIN1_RA: FIN1_RA, FIN2_RA: FIN2_RA, finAngle: finAngle, finCos: finCos, finSin: finSin, FIN2_COS: FIN2_COS, FIN2_SIN: FIN2_SIN, VARIETY: VARIETY, DIP: DIP, PULL: PULL, FLICK: FLICK, SHAKE: SHAKE, END: END, RING_LIFE: RING_LIFE, DROP_LIFE: DROP_LIFE, BACK: BACK, HIGH: HIGH, SWAY: SWAY, CURL: CURL, SINK: SINK, SQUASH: SQUASH, SEEN: SEEN, LEG: LEG, HAND: HAND, TOES: TOES, FLOAT: FLOAT, SINKING: SINKING, STEP: STEP, BEND: BEND, N: N, RAMP: RAMP, DOT: DOT, DEG: DEG, SUB: SUB }
})()
export const clamp = koiMath.clamp
export const sstep = koiMath.sstep
export const lerp = koiMath.lerp
export const h2 = koiMath.h2
export const noise = koiMath.noise
export const lattice = koiMath.lattice
export const fastNoise = koiMath.fastNoise
export const caus = koiMath.caus
export const seeded = koiMath.seeded
export const mixC = koiMath.mixC
export const mul = koiMath.mul
export const pack = koiMath.pack
export const css = koiMath.css
export const hsl = koiMath.hsl
export const halfW = koiMath.halfW
export const tailW = koiMath.tailW
export const fin = koiMath.fin
export const classify = koiMath.classify
export const markings = koiMath.markings
export const inPatch = koiMath.inPatch
export const skin = koiMath.skin
export const varietyOf = koiMath.varietyOf
export const ease = koiMath.ease
export const track = koiMath.track
export const lineGlyph = koiMath.lineGlyph
export const LAT = koiMath.LAT
export const lattices = koiMath.lattices
export const cssCache = koiMath.cssCache
export const BODY_END = koiMath.BODY_END
export const hit = koiMath.hit
export const FIN1_RA = koiMath.FIN1_RA
export const FIN2_RA = koiMath.FIN2_RA
export const finAngle = koiMath.finAngle
export const finCos = koiMath.finCos
export const finSin = koiMath.finSin
export const FIN2_COS = koiMath.FIN2_COS
export const FIN2_SIN = koiMath.FIN2_SIN
export const VARIETY = koiMath.VARIETY
export const DIP = koiMath.DIP
export const PULL = koiMath.PULL
export const FLICK = koiMath.FLICK
export const SHAKE = koiMath.SHAKE
export const END = koiMath.END
export const RING_LIFE = koiMath.RING_LIFE
export const DROP_LIFE = koiMath.DROP_LIFE
export const BACK = koiMath.BACK
export const HIGH = koiMath.HIGH
export const SWAY = koiMath.SWAY
export const CURL = koiMath.CURL
export const SINK = koiMath.SINK
export const SQUASH = koiMath.SQUASH
export const SEEN = koiMath.SEEN
export const LEG = koiMath.LEG
export const HAND = koiMath.HAND
export const TOES = koiMath.TOES
export const FLOAT = koiMath.FLOAT
export const SINKING = koiMath.SINKING
export const STEP = koiMath.STEP
export const BEND = koiMath.BEND
export const N = koiMath.N
export const RAMP = koiMath.RAMP
export const DOT = koiMath.DOT
export const DEG = koiMath.DEG
export const SUB = koiMath.SUB
