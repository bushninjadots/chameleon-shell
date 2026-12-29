.pragma library

// NotesForce — where the dots of the notes' graph lie. Each place has its own ground (anchors), its notes gather there, joined ones pull
// at each other, all of them keep apart. `heat` falls with every step; at REST nothing moves any more, so the graph can stop drawing.
// A dot is { x, y, vx, vy }, in the graph's own units around 0, 0. Pure; checked by tools/notes-web-check.mjs.

var REST = 0.02, COOL = 0.982

// places around the middle, wider or higher with the room -> { id: { x, y } }
function anchors(places, w, h) {
    var a = Math.pow(Math.max(0.4, Math.min(2.4, h > 0 ? w / h : 1)), 0.78), n = places.length, r = n < 3 ? 105 : 62 + n * 21, out = {}
    places.forEach(function (p, i) {
        var t = -Math.PI * 0.72 + i / n * Math.PI * 2
        out[p.id] = n === 2 ? { x: 0, y: (i ? 1 : -1) * r / a } : { x: Math.cos(t) * r * a, y: Math.sin(t) * r / a }
    })
    return out
}
// a number that is always the same for the same words, 0..1: a graph opened twice looks the same
function seed(s) { var h = 2166136261; for (var i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619) } return ((h ^ (h >>> 15)) >>> 0) / 4294967296 }

// the dots of `nodes`, the ones that are there already where they are; a new one starts beside what it is joined to
function place(dots, nodes, anchor, near) {
    var out = {}
    nodes.forEach(function (n) { if (dots[n.id]) out[n.id] = dots[n.id] })
    nodes.forEach(function (n) {
        if (out[n.id]) return
        var j = (near[n.id] || []).filter(function (id) { return dots[id] })[0], o = j ? dots[j] : anchor[n.place] || { x: 0, y: 0 }, a = seed(n.id) * 6.283, r = 20 + 50 * seed(n.id + "r")
        out[n.id] = { x: o.x + Math.cos(a) * r, y: o.y + Math.sin(a) * r, vx: 0, vy: 0 }
    })
    return out
}
function pull(a, b, len, k) {
    var x = b.x - a.x, y = b.y - a.y, d = Math.sqrt(x * x + y * y) || 1, f = (d - len) / d * k
    a.vx += x * f; a.vy += y * f; b.vx -= x * f; b.vy -= y * f
}
function step(dots, web, anchor, heat) {
    var ns = web.nodes, n = ns.length, L = new Array(n), i, j
    for (i = 0; i < n; i++) L[i] = dots[ns[i].id]
    for (i = 0; i < n; i++) {
        var a = L[i], pa = ns[i].place
        for (j = i + 1; j < n; j++) {
            var b = L[j], x = a.x - b.x, y = a.y - b.y, d = x * x + y * y + 20
            if (d > 40000) continue
            var f = (ns[j].place === pa ? 420 : 760) / d * heat * 0.12
            a.vx += x * f; a.vy += y * f; b.vx -= x * f; b.vy -= y * f
        }
    }
    var at = {}
    for (i = 0; i < n; i++) at[ns[i].id] = ns[i].place
    web.edges.forEach(function (e) { var s = at[e[0]] === at[e[1]]; pull(dots[e[0]], dots[e[1]], s ? 38 : 120, (s ? 0.09 : 0.012) * heat) })
    web.guesses.forEach(function (e) { if (at[e[0]] === at[e[1]]) pull(dots[e[0]], dots[e[1]], 46, 0.03 * heat) })
    var many = {}                                  // a full place holds its notes less tightly, or they would lie on each other
    for (i = 0; i < n; i++) many[ns[i].place] = (many[ns[i].place] || 0) + 1
    for (i = 0; i < n; i++) {
        var o = L[i], c = anchor[ns[i].place], k = 0.022 * heat * Math.min(1, 14 / many[ns[i].place])
        if (c) { o.vx += (c.x - o.x) * k; o.vy += (c.y - o.y) * k }
        o.vx *= 0.78; o.vy *= 0.78
        var v = Math.sqrt(o.vx * o.vx + o.vy * o.vy), m = v > 30 ? 30 / v : 1
        o.x += o.vx * m; o.y += o.vy * m
    }
    return heat * COOL
}
// run it to rest at once, as far as `pairs` compared pairs go (a very full graph would hold the shell up) -> the heat that is left
function settle(dots, web, anchor, heat, pairs) {
    var n = web.nodes.length, left = pairs || Infinity, h = heat
    while (h > REST && left > 0) { h = step(dots, web, anchor, h); left -= n * n / 2 + 1 }
    return h > REST ? h : 0
}

function box(dots, ids) {
    var b = null
    ids.forEach(function (id) { var o = dots[id]; if (!o) return; if (!b) b = { l: o.x, t: o.y, r: o.x, b: o.y }; else { b.l = Math.min(b.l, o.x); b.t = Math.min(b.t, o.y); b.r = Math.max(b.r, o.x); b.b = Math.max(b.b, o.y) } })
    return b
}
// the view { x, y, k } that shows the box in w x h
function fit(b, w, h, side, most) {
    var k = Math.min((w - side * 2) / (b.r - b.l + 20), (h - 150) / (b.b - b.t + 20), most)
    k = Math.max(0.15, k)
    return { x: (b.l + b.r) / 2, y: (b.t + b.b) / 2 - 8 / k, k: k }
}

// ── names ── which are drawn, and where: one that would cover another name or a dot is left out. want: [{ id, x, y, r, w, h, must }],
// the ones that matter most first, `taken` boxes [l, t, r, b] that are used already -> { id: { x, y } }
function names(want, taken, w, h) {
    var used = taken.slice(), out = {}, dots = want.concat()
    function clash(b, id) {
        for (var i = 0; i < used.length; i++) { var u = used[i]; if (b[0] < u[2] && b[2] > u[0] && b[1] < u[3] && b[3] > u[1]) return true }
        for (i = 0; i < dots.length; i++) { var d = dots[i]; if (d.id !== id && b[0] < d.x + d.r && b[2] > d.x - d.r && b[1] < d.y + d.r && b[3] > d.y - d.r) return true }
        return false
    }
    want.forEach(function (n) {
        if (!n.w) return
        var r = n.r + 7, hh = n.h / 2, spots = [[n.x + r, n.y - hh], [n.x - r - n.w, n.y - hh], [n.x - n.w / 2, n.y + r], [n.x - n.w / 2, n.y - r - n.h]], at = null
        for (var i = 0; i < 4 && !at; i++) {
            var s = spots[i]
            if (s[0] < 2 || s[0] + n.w > w - 2 || s[1] < 0 || s[1] + n.h > h) continue
            if (!clash([s[0] - 3, s[1], s[0] + n.w + 3, s[1] + n.h], n.id)) at = s
        }
        if (!at && n.must) at = [Math.max(2, Math.min(w - n.w - 2, n.x - n.w / 2)), Math.max(0, Math.min(h - n.h, n.y + r))]
        if (!at) return
        used.push([at[0] - 3, at[1], at[0] + n.w + 3, at[1] + n.h])
        out[n.id] = { x: at[0], y: at[1] }
    })
    return out
}
// how far (x, y) is from the line a-b
function reach(x, y, a, b) {
    var X = b.x - a.x, Y = b.y - a.y, t = Math.max(0, Math.min(1, ((x - a.x) * X + (y - a.y) * Y) / (X * X + Y * Y || 1)))
    return Math.sqrt(Math.pow(a.x + X * t - x, 2) + Math.pow(a.y + Y * t - y, 2))
}
