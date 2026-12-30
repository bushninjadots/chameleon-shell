.pragma library
// InkMath — pure maths for Inkform Music, shared by MusicStage and its looks and tested by tools/music-check.mjs.
// Spectrum in: AudioService.spectrum, 32 bins 0..1. Angles in radians. A look is drawn in the design's own units, on a stage
// of 1920 by 1080; `unit` is how many pixels one of them is in this window.

var LOOKS = ["record", "water", "glass"]
var PARTS = 240               // the loudness of a song, in this many parts

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }
function look(id) { return LOOKS.indexOf(id) < 0 ? LOOKS[0] : id }
function after(id) { return LOOKS[(LOOKS.indexOf(look(id)) + 1) % LOOKS.length] }
function avg(spec, a, b) {
    if (!spec || !spec.length) return 0
    var s = 0, n = 0
    for (var i = a; i <= b && i < spec.length; i++) { s += Number(spec[i]) || 0; n++ }
    return n ? s / n : 0
}
// bass / mid / high from 32 bins
function bands(spec) { return { bass: avg(spec, 0, 2), mid: avg(spec, 3, 11), high: avg(spec, 12, 31) } }
function loudness(b) { return clamp((b.bass * 0.5 + b.mid * 0.35 + b.high * 0.15) * 1.3, 0, 1) }
// one smoothing step x += (raw - x) * k
function follow(x, raw, k) { return x + (raw - x) * k }

function fmt(sec) {
    var s = Math.max(0, Math.floor(Number(sec) || 0)), m = Math.floor(s / 60)
    return m + ":" + (s % 60 < 10 ? "0" : "") + (s % 60)
}
function songs(n) { return n === 1 ? "1 song" : n + " songs" }
function fmtLong(sec) {
    var s = Math.max(0, Math.floor(Number(sec) || 0)), h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60)
    return h ? h + " h " + m + " min" : m + " min"
}
// drag around the centre: signed angle change between two pointer positions, unwrapped to -pi..pi
function angleDelta(cx, cy, x0, y0, x1, y1) {
    var d = Math.atan2(y1 - cy, x1 - cx) - Math.atan2(y0 - cy, x0 - cx)
    if (d > Math.PI) d -= Math.PI * 2
    if (d < -Math.PI) d += Math.PI * 2
    return d
}

// ── where things go ── wide: the picture on the left, the words on the right. A narrow window (tiled to half a screen) has
// the picture above the words. In px; the words never get smaller than at seven tenths of the design.
function shape(w, h, glass) {
    var wide = w >= h * 1.2, s = { wide: wide }, k, unit
    if (wide) {
        k = s.k = clamp(Math.min(w / 1920, h / 1080), 0.7, 2)
        s.w = 590 * k; s.x = w - 650 * k
        unit = Math.min(s.x / 1270, h / 1080)
        var spare = Math.max(0, s.x / unit - 1270) / 3, tall = (h / unit - 1080) / 2
        s.record = { unit: unit, x: 330 + spare, y: 590 + tall }
        s.water = { unit: unit, x: spare, y: tall, side: -2.05, words: s.x / unit - spare }
        s.dim = [w * 0.47, w * 0.69]
        s.title = 84 * k
    } else {
        k = s.k = clamp(Math.min(w / 1080, h / 1400), 0.7, 2)
        s.w = w - 96 * k; s.x = 48 * k
        var pic = h * 0.42, ro = Math.min(0.46 * w, pic * 0.62)
        unit = ro / 850
        s.record = { unit: unit, x: w / 2 / unit, y: (pic - 10) / unit - 850 }
        unit = pic / 760
        s.water = { unit: unit, x: w / unit / 2 - 960, y: 0, side: 0, words: -1000 }
        s.dim = [pic * 0.7, pic * 1.05]
        s.title = pic + 16 * k
    }
    s.tabs = s.title + 156 * k
    s.body = s.title + 212 * k
    s.line = h - (wide ? 156 : 124) * k
    s.controls = glass ? h - (wide ? 148 : 96) * k : s.line - 66 * k
    s.bodyH = Math.max(60, s.controls - s.body - 20 * k)
    return s
}

// ── the record ── radii of the design: rim 850, first groove 828, last 354, label 290; the arm turns round a point up right
var RIM = 850, FIRST = 828, LAST = 354, LABEL = 290, ARM = 700, PIVOT = [820, -494]
var TURN = 30                 // seconds of the song in one turn by hand
function needle(progress) { return FIRST - (FIRST - LAST) * clamp(progress, 0, 1) }
function groove(r) { return clamp((FIRST - r) / (FIRST - LAST), 0, 1) }
// the needle's place for its distance r from the middle, and the way from it to the pivot in degrees
function arm(r) {
    var dx = PIVOT[0], dy = PIVOT[1], d = Math.sqrt(dx * dx + dy * dy)
    var a = (r * r - ARM * ARM + d * d) / (2 * d), h = Math.sqrt(Math.max(0, r * r - a * a))
    var x = (a * dx - h * dy) / d, y = (a * dy + h * dx) / d
    return { x: x, y: y, angle: Math.atan2(dy - y, dx - x) * 180 / Math.PI }
}

// ── the water ── where a point of the picture is on the water: [across, away], or null above it and on the cover
function onWater(x, y, side) {
    if (y < 562 || (y < 716 && Math.abs(x - 960 - side * 1500 / 9) < 313)) return null
    var t = 1500 / (y - 548)
    return [(x - 960) / 1500 * t, t]
}

// ── the loudness of the song ── parts 0..1; -1: not known yet
function unknown() { var a = []; for (var i = 0; i < PARTS; i++) a.push(-1); return a }
// a stream or another player: what was heard fills the parts it played in, both included
function heard(levels, from, to, level) {
    var a = levels.slice()
    for (var i = Math.max(0, from); i <= Math.min(PARTS - 1, to); i++) a[i] = clamp(level, 0, 1)
    return a
}
function clean(list) { return Array.isArray(list) && list.length === PARTS && list.every(function (v) { return typeof v === "number" && v >= 0 && v <= 1 }) ? list : null }

// ── the light of a cover without a strong colour (RGBA bytes) ── what its bright parts have together; null: a black one
function glow(bytes) {
    var r = 0, g = 0, b = 0
    for (var i = 0; i + 3 < bytes.length; i += 4) {
        var w = Math.pow((bytes[i] + bytes[i + 1] + bytes[i + 2]) / 765, 2)
        r += bytes[i] * w; g += bytes[i + 1] * w; b += bytes[i + 2] * w
    }
    var top = Math.max(r, g, b)
    return top < bytes.length * 0.05 ? null : [r / top, g / top, b / top]
}
