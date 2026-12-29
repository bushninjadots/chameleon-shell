.pragma library

// EqMath — the equaliser's sums, for services/EqualiserService.qml and the player (modules/music/Eq*.qml): the curve of a
// list of points, and the controls of the filters that make it (tools/equaliser.py). A point is [shape, Hz, dB, Q].
// Pure: tools/equaliser-check.mjs.

var LOWEST = 20, HIGHEST = 20000, MOST = 12, DB = 12      // the picture's ends, points, dB up or down
var SHAPES = ["hill", "low", "high", "cut", "top"]        // hill; all below, all above; cut below, cut above
var HILLS = 8                                             // of the other shapes there is one each
var OPEN = 200000                                         // Hz: where "top" lets everything through; the others do at 0

var PRESETS = [
    { id: "flat", points: [] },
    { id: "bass", points: [["low", 75, 6.5, 0.7], ["hill", 260, -2.5, 1]] },
    { id: "voice", points: [["cut", 70, 0, 0.7], ["hill", 300, -3.5, 0.9], ["hill", 2800, 4, 0.8], ["high", 9500, 1.5, 0.7]] },
    { id: "night", points: [["low", 90, -7, 0.7], ["hill", 2200, 2.5, 0.6], ["high", 7000, -3, 0.7]] },
    { id: "bright", points: [["low", 60, 3, 0.7], ["hill", 420, -2.5, 0.8], ["hill", 4200, 1.5, 1], ["high", 10000, 5, 0.7]] },
    { id: "small", points: [["cut", 85, 0, 0.8], ["hill", 150, 4.5, 1], ["hill", 900, -2, 1], ["hill", 3200, 2.5, 1]] }
]

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }
function hz(x) { return LOWEST * Math.pow(HIGHEST / LOWEST, x) }              // from a place 0..1 on the picture
function place(f) { return Math.log(f / LOWEST) / Math.log(HIGHEST / LOWEST) }
function cuts(shape) { return shape === "cut" || shape === "top" }             // these have no dB of their own

// the points there can be out of anything (a file, a drag): the right shapes, not too many, inside the ends
function clean(list) {
    var out = [], had = {}
    if (!Array.isArray(list)) return out
    for (var i = 0; i < list.length && out.length < MOST; i++) {
        var p = list[i]
        if (!Array.isArray(p) || SHAPES.indexOf(p[0]) < 0 || !p.slice(1, 4).every(function (v) { return typeof v === "number" && isFinite(v) }) || p.length < 4) continue
        had[p[0]] = (had[p[0]] || 0) + 1
        if (had[p[0]] > (p[0] === "hill" ? HILLS : 1)) continue
        out.push([p[0], clamp(p[1], LOWEST, HIGHEST), cuts(p[0]) ? 0 : clamp(p[2], -DB, DB), clamp(p[3], 0.3, 8)])
    }
    return out
}
// may point `i` take this shape (i < 0: a new point)
function free(points, i, shape) {
    var n = 0
    for (var j = 0; j < points.length; j++) if (j !== i && points[j][0] === shape) n++
    return n < (shape === "hill" ? HILLS : 1)
}

// one filter as b0 b1 b2 a0 a1 a2, the way PipeWire's bq_* filters work them out
function filter(p, rate) {
    var w = 2 * Math.PI * Math.min(p[1], rate * 0.499) / rate, s = Math.sin(w), c = Math.cos(w), A = Math.pow(10, p[2] / 40), al = s / (2 * p[3]), r = 2 * Math.sqrt(A) * al
    if (p[0] === "hill") return [1 + al * A, -2 * c, 1 - al * A, 1 + al / A, -2 * c, 1 - al / A]
    if (p[0] === "cut") return [(1 + c) / 2, -(1 + c), (1 + c) / 2, 1 + al, -2 * c, 1 - al]
    if (p[0] === "top") return [(1 - c) / 2, 1 - c, (1 - c) / 2, 1 + al, -2 * c, 1 - al]
    if (p[0] === "low") return [A * (A + 1 - (A - 1) * c + r), 2 * A * (A - 1 - (A + 1) * c), A * (A + 1 - (A - 1) * c - r), A + 1 + (A - 1) * c + r, -2 * (A - 1 + (A + 1) * c), A + 1 + (A - 1) * c - r]
    return [A * (A + 1 + (A - 1) * c + r), -2 * A * (A - 1 + (A + 1) * c), A * (A + 1 + (A - 1) * c - r), A + 1 - (A - 1) * c + r, 2 * (A - 1 - (A + 1) * c), A + 1 - (A - 1) * c - r]
}
function gain(k, f, rate) {
    var w = 2 * Math.PI * f / rate, c1 = Math.cos(w), c2 = Math.cos(2 * w), s1 = Math.sin(w), s2 = Math.sin(2 * w)
    function m(a, b, c) { var x = a + b * c1 + c * c2, y = b * s1 + c * s2; return x * x + y * y }
    return 10 * Math.log(Math.max(1e-9, m(k[0], k[1], k[2]) / m(k[3], k[4], k[5]))) / Math.LN10
}
// the curve in dB at n places from the lowest to the highest
function curve(points, n) {
    var ks = points.map(function (p) { return filter(p, 48000) }), out = []
    for (var i = 0; i < n; i++) {
        var f = hz(i / (n - 1)), g = 0
        for (var j = 0; j < ks.length; j++) g += gain(ks[j], f, 48000)
        out.push(g)
    }
    return out
}
function at(list, x) {
    var i = clamp(x, 0, 1) * (list.length - 1), j = Math.min(list.length - 2, Math.floor(i))
    return list[j] + (list[j + 1] - list[j]) * (i - j)
}
// how much quieter everything gets, so that what is lifted never breaks up
function room(points) { return -Math.max(0, Math.max.apply(null, curve(points, 128))) }

// what tools/equaliser.py takes: every filter, each time; one that isn't used lets everything through
function controls(points) {
    var out = ["pre:Mult", Math.pow(10, room(points) / 20)], used = {}, hill = 0
    points.forEach(function (p) { used[p[0] === "hill" ? "hill" + hill++ : p[0]] = p })
    var names = ["cut", "low"]
    for (var i = 0; i < HILLS; i++) names.push("hill" + i)
    names.concat(["high", "top"]).forEach(function (n) {
        var p = used[n]
        out.push(n + ":Freq", p ? p[1] : n === "top" ? OPEN : 0, n + ":Q", p ? p[3] : 0.7, n + ":Gain", p ? p[2] : 0)
    })
    return out
}

// ── even out ── `mean`: how loud each part of the song was on average, low to high. What stands out from the song's own
// slope comes down, what is buried comes up: seven points, at most 6 dB, and only two thirds of the way.
function even(mean, freqs) {
    var xs = [], ys = [], i
    for (i = 0; i < mean.length; i++) if (mean[i] > 0.004) { xs.push(place(freqs[i])); ys.push(20 * Math.log(mean[i]) / Math.LN10) }
    if (xs.length < mean.length / 3) return null                               // too little to go by
    var n = xs.length, sx = 0, sy = 0, sxx = 0, sxy = 0
    for (i = 0; i < n; i++) { sx += xs[i]; sy += ys[i]; sxx += xs[i] * xs[i]; sxy += xs[i] * ys[i] }
    var b = (n * sxy - sx * sy) / Math.max(1e-6, n * sxx - sx * sx), a = (sy - b * sx) / n, out = []
    ;[60, 150, 400, 1000, 2600, 6000, 12000].forEach(function (f, j, all) {
        var x = place(f), s = 0, k = 0
        for (var m = 0; m < n; m++) if (Math.abs(xs[m] - x) < 0.07) { s += ys[m] - (a + b * xs[m]); k++ }
        var g = k ? clamp(Math.round(-s / k * 0.67 * 2) / 2, -6, 6) : 0
        if (g) out.push([j === 0 ? "low" : j === all.length - 1 ? "high" : "hill", f, g, j === 0 || j === all.length - 1 ? 0.7 : 1])
    })
    return out
}

function sayHz(f) { return f < 1000 ? Math.round(f) + " Hz" : (f / 1000).toFixed(f < 9950 ? 1 : 0) + " kHz" }
function sayDb(g) { return (g > 0.04 ? "+" : g < -0.04 ? "\u2212" : "") + Math.abs(g).toFixed(1) + " dB" }

// two bytes for a number 0..1, for a picture that carries numbers (modules/music/EqPicture.qml)
function pack(data, o, v) {
    var n = Math.round(clamp(v, 0, 1) * 65535)
    data[o] = n >> 8; data[o + 1] = n & 255; data[o + 2] = 0; data[o + 3] = 255
}
