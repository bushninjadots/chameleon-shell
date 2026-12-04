.pragma library

// ReactorGeom — pure helpers for the Corner Reactor (modules/reactor/): corner parsing, time format, the tick ring and
// panel outlines, lyric timing, spectrum resampling, transport glyphs. Checked by tools/reactor-check.mjs.

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }

// layout.reactor.corner: "bottom-left" | "bottom-right" | "top-left" | "top-right" (short tl/tr/bl/br accepted)
function corner(value) {
    var s = String(value || "bottom-left").toLowerCase()
    var right = s.indexOf("right") >= 0 || s === "tr" || s === "br"
    var top = s.indexOf("top") >= 0 || s === "tl" || s === "tr"
    return { left: !right, top: top }
}

function pad2(n) { n = Math.max(0, Math.floor(Number(n) || 0)); return (n < 10 ? "0" : "") + n }
function fmt(sec) {
    var s = Math.max(0, Math.floor(Number(sec) || 0))
    var h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60)
    return (h > 0 ? h + ":" + pad2(m) : String(m)) + ":" + pad2(s % 60)
}
function wrap360(a) { return ((a % 360) + 360) % 360 }

// 0..1 around the dial, clockwise from 12 o'clock, for a point (dx, dy) from the centre (y down)
function ringFraction(dx, dy) {
    var a = Math.atan2(dy, dx) + Math.PI / 2
    if (a < 0) a += Math.PI * 2
    return a / (Math.PI * 2)
}

// radial ticks around (c, c): every `every`-th tick is longLen, the rest len (sandbox geometry.tickRing)
function tickRing(c, r, count, len, every, longLen) {
    var d = ""
    for (var i = 0; i < count; i++) {
        var a = (i / count) * Math.PI * 2 - Math.PI / 2, l = i % every === 0 ? longLen : len
        var ca = Math.cos(a), sa = Math.sin(a)
        d += "M " + (c + ca * r).toFixed(2) + " " + (c + sa * r).toFixed(2)
           + " L " + (c + ca * (r - l)).toFixed(2) + " " + (c + sa * (r - l)).toFixed(2) + " "
    }
    return d
}

// chamfered HUD plate with a notched top edge (sandbox drawPanelShape), drawn for a left corner; mirror for right
function panelPath(w, h) {
    var n = Math.round(w * 0.42), b = Math.round(w * 0.36)
    var p = [[0, 18], [18, 0], [n, 0], [n + 14, 12], [w - 22, 12], [w, 34], [w, h - 18], [w - 18, h], [b, h], [b - 12, h - 12], [12, h - 12], [0, h - 24]]
    return "M " + p.map(function (q) { return q[0] + " " + q[1] }).join(" L ") + " Z"
}
function hatchPath(w) {
    var n = Math.round(w * 0.42), d = ""
    for (var i = 0; i < 7; i++) {
        var x = n + 30 + i * 9
        d += "M " + x + " 4 L " + (x + 6) + " 4 L " + (x + 1) + " 11 L " + (x - 5) + " 11 Z "
    }
    return d
}

// index of the synced line sung at pos (-1 before the first)
function lineAt(lines, pos) {
    var lo = 0, hi = (lines || []).length - 1, ans = -1
    while (lo <= hi) {
        var mid = (lo + hi) >> 1
        if (lines[mid].t <= pos) { ans = mid; lo = mid + 1 } else hi = mid - 1
    }
    return ans
}
// karaoke wipe 0..1 across line i: done at 82 % of the gap to the next line (sandbox music.lyric)
function lineProgress(lines, i, pos) {
    if (!lines || i < 0 || i >= lines.length) return 0
    var t = lines[i].t, next = i + 1 < lines.length ? lines[i + 1].t : t + 4
    return clamp((pos - t) / (Math.max(0.4, next - t) * 0.82), 0, 1)
}

// linear resample of a 0..1 spectrum to n bins
function resample(spec, n) {
    var out = [], len = (spec || []).length
    for (var k = 0; k < n; k++) {
        if (!len) { out.push(0); continue }
        var f = (k / Math.max(1, n - 1)) * (len - 1), i = Math.floor(f), t = f - i
        var a = Number(spec[i]) || 0, b = Number(spec[Math.min(len - 1, i + 1)]) || 0
        out.push(clamp(a + (b - a) * t, 0, 1))
    }
    return out
}
function kick(spec) {
    if (!spec || !spec.length) return 0
    var n = Math.min(3, spec.length), s = 0
    for (var i = 0; i < n; i++) s += Number(spec[i]) || 0
    return clamp(s / n, 0, 1)
}

// the orbiting caption, repeated to fill exactly n characters
function ringText(parts, n) {
    var seg = parts.filter(function (p) { return String(p || "").trim() }).map(function (p) { return String(p).toUpperCase() }).join(" // ") + " // "
    if (seg.length < 6) seg = "AUD.SYS // IDLE // "
    var s = ""
    while (s.length < n) s += seg
    return s.slice(0, n)
}

// transport glyphs on a 14x14 grid (solid: filled)
var glyphs = {
    play: { d: "M 4 2.5 L 11.5 7 L 4 11.5 Z", solid: true },
    pause: { d: "M 3.5 2.5 L 6 2.5 L 6 11.5 L 3.5 11.5 Z M 8 2.5 L 10.5 2.5 L 10.5 11.5 L 8 11.5 Z", solid: true },
    prev: { d: "M 2.5 2.5 L 4.5 2.5 L 4.5 11.5 L 2.5 11.5 Z M 11.5 2.5 L 5 7 L 11.5 11.5 Z", solid: true },
    next: { d: "M 9.5 2.5 L 11.5 2.5 L 11.5 11.5 L 9.5 11.5 Z M 2.5 2.5 L 9 7 L 2.5 11.5 Z", solid: true },
    shuffle: { d: "M 1.5 4 L 4.5 4 L 9.5 10 L 12.5 10 M 1.5 10 L 4.5 10 L 9.5 4 L 12.5 4 M 10.5 2 L 12.5 4 L 10.5 6 M 10.5 8 L 12.5 10 L 10.5 12", solid: false },
    loop: { d: "M 2 7 L 2 5 L 3.5 3.5 L 11.5 3.5 M 9.5 1.5 L 11.5 3.5 L 9.5 5.5 M 12 7 L 12 9 L 10.5 10.5 L 2.5 10.5 M 4.5 8.5 L 2.5 10.5 L 4.5 12.5", solid: false }
}
