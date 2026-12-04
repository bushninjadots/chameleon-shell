.pragma library
// CyberMath — pure helpers for the Neon Noir HUD rail (port of the pen.dev sandbox cyberbar.js). No QML types here;
// tools/pen-cyber-check.mjs loads this file through vm to check the geometry, fit and decode rules.

var GLYPHS = "▓▒░<>/\\|#%&*01ABCDEF"

function pad2(n) { n = Math.max(0, Math.floor(Number(n) || 0)); return n < 10 ? "0" + n : String(n) }
function pad3(n) { var s = String(Math.max(0, Math.round(Number(n) || 0))); while (s.length < 3) s = "0" + s; return s }
function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }

// colour mix a→b by t (0..1) with an optional alpha override; inputs are QML colours (r,g,b,a in 0..1)
function mix(a, b, t, alpha) {
    return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, alpha === undefined ? 1 : alpha)
}

// rail silhouette: full-width band whose bottom edge drops into a socket of width sw (0 = no socket), chamfer c = 14
function framePaths(W, T, sw) {
    var c = 14, d = sw > 0 ? 9 : 0, cx = W / 2, a = cx - sw / 2, b = cx + sw / 2
    return {
        fill: "M0 0 H" + W + " V" + (T - c) + " L" + (W - c) + " " + T + " H" + (b + d) + " L" + b + " " + (T + d)
            + " H" + a + " L" + (a - d) + " " + T + " H" + c + " L0 " + (T - c) + " Z",
        edge: "M0 " + (T - c) + " L" + c + " " + T + " H" + (a - d) + " L" + a + " " + (T + d) + " H" + b + " L" + (b + d)
            + " " + T + " H" + (W - c) + " L" + W + " " + (T - c),
        socket: sw > 0 ? "M" + (a + 6) + " " + (T + d + 4) + " H" + (b - 6) : "",
        ticks: "M" + (c + 8) + " " + (T - 3) + " H" + (a - d - 8) + " M" + (b + d + 8) + " " + (T - 3) + " H" + (W - c - 8),
        edgeLength: W - 2 * c + 2 * c * Math.SQRT2 + (sw > 0 ? 2 * d * Math.SQRT2 : 0)
    }
}

// fit: drop low-priority modules (in `order`) until the right side fits in `half`.
// widths: { key: px } for every module currently eligible; returns { dropped: { key: true }, used: px }
function fit(half, widths, order, spacing) {
    var keys = Object.keys(widths), dropped = {}, used = 0, n = 0
    for (var i = 0; i < keys.length; i++) { used += widths[keys[i]]; n++ }
    used += Math.max(0, n - 1) * spacing
    for (var j = 0; j < order.length && used > half; j++) {
        var k = order[j]
        if (widths[k] === undefined || dropped[k]) continue
        dropped[k] = true; used -= widths[k] + spacing
    }
    return { dropped: dropped, used: Math.max(0, used) }
}

// bytes/s → a short readout: "512B", "12.4K", "3.1M"
function fmtRate(bps) {
    var v = Math.max(0, Number(bps) || 0)
    if (v < 1000) return Math.round(v) + "B"
    if (v < 1e6) return (v / 1024).toFixed(v < 1e5 ? 1 : 0) + "K"
    if (v < 1e9) return (v / 1048576).toFixed(1) + "M"
    return (v / 1073741824).toFixed(1) + "G"
}

// polyline / area path over a 0..1 history, drawn into w × h (newest at the right)
function graphPath(hist, w, h, area) {
    var n = hist ? hist.length : 0
    if (n < 2) return ""
    var s = ""
    for (var i = 0; i < n; i++) {
        var x = (i / (n - 1)) * w, y = h - 2 - clamp(Number(hist[i]) || 0, 0, 1) * (h - 4)
        s += (i ? " L" : "M") + x.toFixed(1) + " " + y.toFixed(1)
    }
    return area ? s + " L" + w + " " + h + " L0 " + h + " Z" : s
}
function pushHist(hist, v, max) { var out = (hist || []).slice(-(max - 1)); out.push(v); return out }

// clock modes: 0 time (HH:MM, ss, YYYY.DOY), 1 uptime, 2 hex epoch
function clockParts(mode, d, uptimeS) {
    if (mode === 1) {
        var s = Math.max(0, Math.floor(uptimeS || 0))
        return { t: pad2(Math.floor(s / 3600)) + ":" + pad2(Math.floor(s / 60) % 60), s: pad2(s % 60), d: "UPTIME" }
    }
    if (mode === 2) return { t: Math.floor(d.getTime() / 1000).toString(16).toUpperCase(), s: "", d: "EPOCH/16" }
    var doy = Math.floor((d - new Date(d.getFullYear(), 0, 0)) / 864e5), ds = String(doy)
    while (ds.length < 3) ds = "0" + ds
    return { t: pad2(d.getHours()) + ":" + pad2(d.getMinutes()), s: pad2(d.getSeconds()), d: d.getFullYear() + "." + ds }
}

// decode/scramble: the sandbox's left-to-right resolve over L * 22 + 160 ms; spaces keep their place
function decodeMs(text) { return String(text || "").length * 22 + 160 }
function decodeFrame(text, t, rnd) {
    var s = String(text || ""), L = s.length, pr = t / decodeMs(s), out = ""
    for (var i = 0; i < L; i++) {
        var ch = s.charAt(i)
        out += (i < pr * L || ch === " ") ? ch : GLYPHS.charAt(Math.floor(rnd() * GLYPHS.length) % GLYPHS.length)
    }
    return out
}
