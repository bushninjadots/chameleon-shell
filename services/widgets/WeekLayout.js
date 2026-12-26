.pragma library

// WeekLayout — where everything stands in the Your week widget (modules/widgets/WeekWidget.qml), from its size alone, and
// where each of its dots goes. Pure: tools/week-check.mjs. Rectangles are { x, y, w, h } inside the widget.

var UNITS = [10, 15, 20, 30, 60]         // minutes one dot may stand for: the first whose dots are not too small
var LINE = 1.35                          // a line of words, in its own size
var NAME = 1.34                          // a big name, with the tails of its g and y (numbers have none)

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
function rect(x, y, w, h) { return { x: Math.round(x), y: Math.round(y), w: Math.max(0, Math.round(w)), h: Math.max(0, Math.round(h)) } }

// look: days | cover | strip · o: { meta: smallest size of the words, rows: how many lines the list has, square: the picture is one, artists: how many, chart: false = no dots }
// -> { head: size of the row with the arrows, num, meta, text: { x, y, w }, second: room for the line under the number, sub: its lines,
//      list: { x, y, w, n } | null, chart: rect | null, picture: rect | null, name: { x, w } | null, artists: { x, y, w, n, size, title } | null }
function plan(look, W, H, o) {
    var out = { head: 28, num: 24, meta: o.meta, text: { x: 0, y: 0, w: 1 }, second: true, sub: 1, list: null, chart: null, picture: null, name: null, artists: null }
    if (!(W > 0 && H > 0)) return out
    if (look === "cover") _cover(out, W, H, o)
    else if (look === "strip") _strip(out, W, H, o)
    else _days(out, W, H, o)
    return out
}

function _days(out, W, H, o) {
    var tall = W < 420 && H >= 210, lw = tall ? W : clamp(W * 0.36, 118, 520)
    out.num = Math.round(clamp(Math.min(lw * (tall ? 0.13 : 0.18), H * 0.2), 20, 96))
    out.meta = Math.round(Math.max(o.meta, Math.min(W * 0.02, H * 0.045)))
    out.text = { x: 0, y: 0, w: Math.round(lw) }
    out.sub = tall ? 1 : 2
    var line = out.meta * LINE, words = out.head + out.num * 1.15 + line * out.sub, row = Math.round(line + 6), n = Math.min(o.rows, 5)
    out.second = H >= out.head + out.num * 1.15 + line
    if (out.second && H < words) { out.sub = 1; words -= line }
    if (tall) {
        if (H - words - 10 < 150 + n * row) n = 0
        if (n) out.list = { x: 0, y: Math.round(H - n * row), w: Math.round(W), n: n, row: row }
        out.chart = rect(0, words + 8, W, H - words - 8 - (n ? n * row + 10 : 0))
        return
    }
    n = Math.min(n, Math.floor((H - words - 10) / row))
    if (n > 0) out.list = { x: 0, y: Math.round(H - n * row), w: Math.round(lw), n: n, row: row }
    var gap = clamp(W * 0.035, 12, 48)
    out.chart = rect(lw + gap, 0, W - lw - gap, H)
}

function _cover(out, W, H, o) {
    var tall = W < 420 && H >= 260, shape = o.square ? 1 : 2 / 3
    var ph = tall ? Math.min(H * 0.55, W * 0.42 / shape) : Math.min(H, W * (o.square ? 0.42 : 0.4) / shape), pw = ph * shape, gap = clamp(W * 0.035, 12, 32), x = pw + gap, room = W - x
    out.picture = rect(0, tall ? 0 : (H - ph) / 2, pw, ph)
    out.num = Math.round(clamp(Math.min(room * 0.125, H * 0.2), 16, 72))
    out.meta = Math.round(Math.max(o.meta, Math.min(W * 0.022, H * 0.05)))
    var y = out.picture.y, line = out.meta * LINE
    out.text = { x: Math.round(x), y: y, w: Math.max(1, Math.round(room)) }
    out.name = { x: Math.round(x), w: out.text.w }
    out.second = ph >= out.head + out.num * NAME + line
    out.sub = ph >= out.head + out.num * NAME + line * 2 ? 2 : 1
    var words = out.head + out.num * NAME + line * out.sub, size = Math.round(clamp(Math.min(W, H * 2) * 0.07, line * 2, 72)), top = tall ? y + ph + 12 : y + words + 10, end = tall ? H : y + ph
    var n = Math.min(o.artists, Math.floor((end - top + 8) / (size + 8))), title = n > 0 && end - top >= n * (size + 8) + line
    if (n > 0) out.artists = { x: tall ? 0 : Math.round(x), y: Math.round(tall ? top : end - n * (size + 8) + 8 - (title ? line + 4 : 0)), w: Math.round(tall ? W : room), n: n, size: size, title: title }
}

function _strip(out, W, H, o) {
    out.num = Math.round(clamp(H * 0.32, 18, 60))
    out.meta = Math.round(Math.max(o.meta, Math.min(H * 0.12, W * 0.02)))
    var narrow = W < 520, lw = narrow ? Math.max(118, W * 0.42) : clamp(W * 0.32, 180, 420), line = out.meta * LINE
    out.second = H >= out.head + out.num * 1.15 + line
    var words = out.head + out.num * 1.15 + (out.second ? line : 0)
    out.text = { x: 0, y: Math.max(0, Math.round((H - words) / 2)), w: Math.round(lw) }
    var end = W
    if (!narrow && o.rows > 0) {
        var pw = Math.min(W * 0.17, o.square ? H * 0.84 : H * 2 / 3), ph = o.square ? pw : pw * 1.5, nw = W >= 700 ? clamp(W * 0.2, 130, 300) : 0
        out.picture = rect(W - nw - (nw ? 12 : 0) - pw, (H - ph) / 2, pw, ph)
        if (nw) out.name = { x: Math.round(W - nw), w: Math.round(nw) }
        end = out.picture.x - 20
    }
    out.chart = rect(lw + 14, 0, end - lw - 14, H)
}

// ── the dots ──
// top / bottom: seconds of the longest day above and below the row of days (0: that side is not shown)
// -> { unit, c: dots side by side, z: one dot's place, up, down: rows, axis: height of the row of days, y0: its top, x, col, gutter, words, px, side }
function measure(box, top, bottom, meta) {
    var wide = box.w >= 270, gutter = wide ? Math.round(meta * 5.8) : 26, w = Math.max(1, box.w - gutter), col = w / 7
    var px = Math.round(clamp(col * 0.32, 9, meta)), axis = Math.round(px * LINE + 8), best = null
    for (var u = 0; u < UNITS.length; u++) {
        var up = top ? Math.max(1, Math.ceil(Math.max(top, 7200) / 60 / UNITS[u])) : 0, down = bottom ? Math.max(1, Math.ceil(Math.max(bottom, 7200) / 60 / UNITS[u])) : 0
        best = null
        for (var c = 1; c < 9; c++) {
            var ru = Math.ceil(up / c), rd = Math.ceil(down / c), z = Math.min(col * 0.8 / c, (box.h - axis) / Math.max(1, ru + rd), 24)
            if (!best || z > best.z + 0.05) best = { unit: UNITS[u], c: c, z: z, up: ru, down: rd }
        }
        if (best.z >= 6) break
    }
    best.z = Math.max(1, best.z)
    best.axis = axis; best.px = px; best.x = box.x + gutter; best.col = col; best.gutter = gutter; best.words = wide; best.left = box.x
    best.y0 = Math.round(box.y + (box.h - axis - (best.up + best.down) * best.z) / 2 + best.up * best.z)
    best.short = col < 34
    return best
}

// seconds of the parts of one day -> how many dots each gets. Together they are the day's own number, and never none for a day with something in it
function share(parts, unit) {
    var sum = parts.reduce(function (n, p) { return n + p }, 0), all = Math.round(sum / 60 / unit), run = 0, given = 0
    if (!all && sum >= 60) return parts.map(function (p, i) { return i === parts.indexOf(Math.max.apply(null, parts)) ? 1 : 0 })
    return parts.map(function (p) { run += p; var to = Math.round(run / 60 / unit), n = to - given; given = to; return n })
}

// week: seven { games: [{ rank, secs }] in the order they are stacked, music: seconds } -> [{ x, y, size, tone: 0 1 2 (games by rank) | 3 (music), day }], x and y the middle
function dots(m, week) {
    var out = [], size = m.z * 0.78
    week.forEach(function (d, i) {
        var left = m.x + m.col * (i + 0.5) - m.c * m.z / 2, n = 0
        var put = function (count, tone, up) {
            for (var k = 0; k < count; k++, n++) {
                var row = Math.floor(n / m.c)
                out.push({ x: left + (n % m.c + 0.5) * m.z, y: up ? m.y0 - (row + 0.5) * m.z : m.y0 + m.axis + (row + 0.5) * m.z, size: size, tone: tone, day: i })
            }
        }
        if (m.up) share(d.games.map(function (g) { return g.secs }), m.unit).forEach(function (c, j) { put(c, Math.min(2, d.games[j].rank), true) })
        n = 0
        if (m.down) put(share([d.music], m.unit)[0], 3, false)
    })
    return out
}
