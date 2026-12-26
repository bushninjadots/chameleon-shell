.pragma library

// SongsLayout — where everything stands in the Your songs widget (modules/widgets/SongsWidget.qml), from its size alone, and
// where its rings go. Pure: tools/song-widgets-check.mjs. Positions are inside the widget.

var LINE = 1.35                          // a line of words, in its own size
var UNITS = [1, 2, 5, 10, 20, 50, 100, 200, 500]
var PITCH = 12                           // one ring's place in a row

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

// look: top | song | strip · o: { meta: smallest size of the words, songs: how many there are }
function plan(look, W, H, o) {
    var meta = Math.round(Math.max(o.meta, Math.min(W * 0.022, H * 0.034, 22))), out = { meta: meta, line: meta * LINE, head: 28, sub: false, cover: null, x: 0, w: 1, title: 16, artist: false, plays: 0, rings: null, rows: null, facts: null, chart: null, items: null }
    if (!(W > 0 && H > 0)) return out
    if (look === "strip") return _strip(out, W, H, o)
    if (look === "song") return _song(out, W, H)
    return _top(out, W, H, o)
}
function _beside(out, W, y, c) {
    var gap = clamp(W * 0.035, 10, 28)
    out.cover = { x: 0, y: Math.round(y), w: Math.round(c) }
    out.x = Math.round(c + gap); out.w = Math.max(1, Math.round(W - c - gap))
}
function _top(out, W, H, o) {
    out.sub = H >= 150
    var y = 28 + (out.sub ? out.line + 12 : 4), free = H - y, row = Math.max(out.line * 2 + 10, 44), want = Math.min(5, Math.max(0, o.songs - 1))
    var c = Math.min(clamp(Math.min(H * 0.28, W * 0.34), 44, 300), free), n = clamp(Math.floor((free - c - 10) / row), 0, want)
    c = Math.min(clamp(Math.min(H * 0.5, W * (n ? 0.32 : 0.42)), 44, 400), free - (n ? 10 + n * row : 0))      // the first cover takes what the rows leave
    _beside(out, W, y, c)
    out.title = Math.round(clamp(Math.min(out.w * 0.115, c * 0.25), 13, 64))
    out.plays = Math.round(clamp(out.title * 0.8, out.meta, 40))
    var words = out.title * 1.2 + out.plays * 1.25
    out.artist = words + out.line <= c
    if (out.artist && words + out.line + 18 <= c) out.rings = { x: out.x, y: Math.round(y + c - 14), w: out.w }
    if (n > 0) {
        var dots = W >= 400, count = Math.round(out.meta * 5.4)
        out.rows = { y: Math.round(y + c + 10), h: row, n: n, count: count, pic: Math.round(row - 8), dots: null }
        if (dots) { var from = Math.round((W - count) * 0.56); out.rows.dots = { x: from, w: Math.max(PITCH, W - count - 12 - from) } }
    }
    return out
}
function _song(out, W, H) {
    var y = 36, c = clamp(Math.min((H - y) * 0.42, W * 0.38), Math.min(40, H - y), 420), facts = out.line * 2
    if (H - y < 120) c = Math.min(H - y, W * 0.38)
    _beside(out, W, y, c)
    out.title = Math.round(clamp(Math.min(out.w * 0.12, c * 0.2), 13, 60))
    out.plays = Math.round(clamp(Math.min(c - out.title * 1.2 - 2, out.w * 0.3) / 1.15, 10, 120))
    out.artist = out.title * 1.2 + out.line + out.plays * 1.15 <= c
    if (!out.artist) out.plays = Math.round(clamp((c - out.title * 1.2) / 1.15, 10, 120))
    y += c + 12
    if (H - y >= facts) { out.facts = { y: Math.round(y), h: facts }; y += facts + 12 }
    if (out.facts && H - y - out.line - 4 >= 48) out.chart = { x: 0, y: Math.round(y), w: Math.round(W), h: Math.round(H - y - out.line - 4) }
    return out
}
function _strip(out, W, H, o) {
    var lw = Math.round(clamp(W * 0.24, 112, 280)), room = W - lw - 16, n = clamp(Math.floor(room / 168), W >= 300 ? 1 : 0, Math.min(4, o.songs))
    out.title = Math.round(clamp(H * 0.26, 16, 44))
    out.w = n ? lw : Math.round(W)
    if (n > 0) out.items = { x: lw + 16, w: Math.floor(room / n), n: n, pic: Math.round(clamp(Math.min(H * 0.72, room / n * 0.34), 32, 120)) }
    return out
}

// ── the rings: { x, y the middle, size, tone 3: in the words' colour | 4: in the accent, day: 0 } as WeekDots draws them ──
// some rows of rings with one measure for them all
function lines(rows, z) {
    var most = rows.reduce(function (n, r) { return Math.max(n, r.n) }, 0), fit = rows.reduce(function (n, r) { return Math.min(n, Math.floor(r.w / PITCH)) }, 1e9), out = []
    if (!rows.length || fit < 1) return out
    var unit = UNITS.filter(function (u) { return Math.ceil(most / u) <= fit })[0] || Math.ceil(most / fit)
    rows.forEach(function (r) { for (var i = 0; i < Math.max(1, Math.round(r.n / unit)) && r.n > 0; i++) out.push({ x: r.x + (i + 0.5) * PITCH, y: r.y, size: z || 9, tone: r.tone, day: 0 }) })
    return out
}
// ten weeks side by side, this one in the accent
function weeks(box, list) {
    var most = Math.max(6, Math.max.apply(null, list)), col = box.w / list.length, best = null, unit = 1
    for (var u = 0; u < UNITS.length; u++) {
        unit = UNITS[u]; best = null
        for (var c = 1; c < 5; c++) { var z = Math.min(col * 0.84 / c, box.h / Math.ceil(Math.ceil(most / unit) / c), 18); if (!best || z > best.z + 0.05) best = { c: c, z: z } }
        if (best.z >= 6 && most / unit <= 60) break
    }
    var out = [], size = best.z * 0.78
    list.forEach(function (n, i) {
        var left = col * (i + 0.5) - best.c * best.z / 2
        for (var k = 0; k < (n > 0 ? Math.max(1, Math.round(n / unit)) : 0); k++) out.push({ x: box.x + left + (k % best.c + 0.5) * best.z, y: box.y + box.h - (Math.floor(k / best.c) + 0.5) * best.z, size: size, tone: i === list.length - 1 ? 4 : 3, day: 0 })
    })
    return out
}
