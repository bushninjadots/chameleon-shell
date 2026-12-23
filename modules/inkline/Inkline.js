.pragma library

// Inkline — the pure parts of the bar's ink line: where the line runs, how far it is lit, and the words it forms.
// A line is a list of pieces [x0, y0, x1, y1] in window px, left to right. The shader reads twelve (inkline-line.vert).

var MAX_PIECES = 12

function clamp(v, lo, hi) { v = Number(v); return v !== v ? lo : v < lo ? lo : v > hi ? hi : v }
function mix(a, b, t) { return a + (b - a) * t }

// one stretch of edge from x0 to x1 at height y, dipping round the bays (cx, w, slope, depth) and leaving out the gaps.
// out: +1 the desktop is below the bar, -1 above it
function edge(x0, x1, y, out, bays, gaps) {
    var pts = [[x0, y]], list = (bays || []).filter(function (b) { return b && b.w > 0 && b.depth > 0.5 })
    list.sort(function (a, b) { return a.cx - b.cx })
    for (var i = 0; i < list.length; i++) {
        var b = list[i], l = b.cx - b.w / 2, r = b.cx + b.w / 2, s = Math.min(b.slope, b.w / 2), d = y + out * b.depth
        if (l < pts[pts.length - 1][0] || r > x1) continue
        pts.push([l, y], [l + s, d], [r - s, d], [r, y])
    }
    pts.push([x1, y])
    var o = []
    for (var k = 1; k < pts.length; k++) {
        var a = pts[k - 1], c = pts[k]
        if (c[0] - a[0] > 0.5) cut([a[0], a[1], c[0], c[1]], gaps || [], o)
    }
    return o
}
// a piece without its gaps ({ a, b } in x)
function cut(p, gaps, o) {
    var parts = [p]
    for (var i = 0; i < gaps.length; i++) {
        var g = gaps[i], next = []
        for (var j = 0; j < parts.length; j++) {
            var q = parts[j], at = function (x) { return q[1] + (q[3] - q[1]) * (x - q[0]) / (q[2] - q[0]) }
            if (g.b <= q[0] || g.a >= q[2]) { next.push(q); continue }
            if (g.a > q[0] + 1) next.push([q[0], q[1], g.a, at(g.a)])
            if (g.b < q[2] - 1) next.push([g.b, at(g.b), q[2], q[3]])
        }
        parts = next
    }
    for (var n = 0; n < parts.length; n++) o.push(parts[n])
}
// at most MAX_PIECES: the shortest go first
function fit(list) {
    var o = list.slice()
    while (o.length > MAX_PIECES) {
        var k = 0
        for (var i = 1; i < o.length; i++) if (o[i][2] - o[i][0] < o[k][2] - o[k][0]) k = i
        o.splice(k, 1)
    }
    return o
}
function lengthOf(p) { var a = p[2] - p[0], b = p[3] - p[1]; return Math.sqrt(a * a + b * b) }
function total(list) { var s = 0; for (var i = 0; i < list.length; i++) s += lengthOf(list[i]); return s }
// the line's height at x, on the nearest piece when x is over a gap
function yAt(list, x, or) {
    var best = or, bd = 1e9
    for (var i = 0; i < list.length; i++) {
        var p = list[i], c = clamp(x, p[0], p[2]), d = Math.abs(c - x)
        if (d < bd) { bd = d; best = p[1] + (p[3] - p[1]) * (p[2] > p[0] ? (c - p[0]) / (p[2] - p[0]) : 0) }
    }
    return best
}
// four pieces as one matrix, in the order Qt.matrix4x4 takes its numbers: column = piece, row = part
function pack(list, from) {
    var o = []
    for (var row = 0; row < 4; row++) for (var col = 0; col < 4; col++) { var p = list[from + col]; o.push(p ? p[row] : 0) }
    return o
}

// up at once, down slowly
function follow(was, now, dt) {
    var o = []
    for (var i = 0; i < 32; i++) { var a = was[i] || 0, b = clamp((now || [])[i] || 0, 0, 1); o.push(a + (b - a) * (1 - Math.exp(-(b > a ? 26 : 8) * dt))) }
    return o
}

// ── the search ── its panel on a screen this wide, shoulders not counted
function searchWidth(w) { return Math.min(1040, Math.max(Math.min(680, w - 56), w - 120)) + 40 }
// a shallow bay that lies wholly under the search's panel: the panel covers it and joins the straight edge
function covers(list, y, x0, x1, deep) {
    return list.every(function (p) {
        var d = Math.max(Math.abs(p[1] - y), Math.abs(p[3] - y))
        return d < 1 || d <= deep && p[0] >= x0 && p[2] <= x1
    })
}

// ── what is said ── { kind, head, text, fault }: head is the bold first part
// NotificationService has already taken the markup out: what still looks like a tag is text
function oneLine(s) { return String(s || "").replace(/\s+/g, " ").trim() }
function words(e, t) {
    var p = Math.round(clamp(e.value, 0, 10) * 100), title = oneLine(e.title), body = oneLine(e.body), app = oneLine(e.app)
    switch (e.kind) {
    case "notify": return { kind: e.kind, head: title || app, text: body, fault: e.urgency === "critical" }
    case "music": return { kind: e.kind, head: title, text: body, fault: false }
    case "volume": return { kind: e.kind, head: e.muted ? t.muted : t.volume, text: e.muted ? "" : p + "%", fault: false }
    case "brightness": return { kind: e.kind, head: t.brightness, text: p + "%", fault: false }
    case "charging": return { kind: e.kind, head: t.charging, text: Math.round(clamp(e.value, 0, 100)) + "%", fault: false }
    case "transfer": return { kind: e.kind, head: title, text: body, fault: Number(e.value) < 0 }
    case "": case undefined: return null
    default: return title || body ? { kind: e.kind, head: title || body, text: title ? body : "", fault: e.fault === true } : null
    }
}
function isLevel(kind) { return kind === "volume" || kind === "brightness" }

// ── panels with a picture ── the stage's page name -> what the ink draws
var pictures = { time: "time", volume: "volume", net: "net", player: "player", battery: "battery", weather: "weather", notifications: "bell", power: "power" }
function pictureOf(page) { return Object.prototype.hasOwnProperty.call(pictures, page) ? pictures[page] : "" }
