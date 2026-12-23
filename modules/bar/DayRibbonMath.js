.pragma library

// DayRibbonMath — pure geometry, time bounds, marker collection, and contour helpers for DayRibbon.qml.

function clamp(v, lo, hi) { return v < lo ? lo : (v > hi ? hi : v) }

function pad2(n) { return (n < 10 ? "0" : "") + n }

function dayKey(d) {
    return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate())
}

// DST-safe midnight-to-midnight bounds for a Date (local or ChronoService.zoned).
function dayBounds(d) {
    var a = new Date(d.getFullYear(), d.getMonth(), d.getDate())
    var b = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1)
    var startMs = a.getTime()
    var endMs = b.getTime()
    var spanMs = Math.max(1, endMs - startMs)
    return {
        startMs: startMs,
        endMs: endMs,
        spanMs: spanMs,
        frac: clamp((d.getTime() - startMs) / spanMs, 0, 1),
        dayKey: dayKey(d)
    }
}

function formatFrac(frac, twelveHour) {
    var mins = clamp(Math.round(clamp(Number(frac) || 0, 0, 1) * 1440), 0, 1439)
    var h24 = Math.floor(mins / 60)
    var m = mins % 60
    if (!twelveHour) return pad2(h24) + ":" + pad2(m)
    var ap = h24 >= 12 ? "PM" : "AM"
    var h12 = (h24 % 12) || 12
    return h12 + ":" + pad2(m) + " " + ap
}

// Collects today's timed calendar reminders and active countdown timers mapped to [0, 1].
function collectMarkers(notes, timers, nowMs, startMs, endMs, todayKey, twelveHour) {
    var span = Math.max(1, endMs - startMs)
    var nowFrac = clamp((nowMs - startMs) / span, 0, 1)
    var out = []
    var listN = Array.isArray(notes) ? notes : []
    for (var i = 0; i < listN.length; i++) {
        var n = listN[i]
        if (!n || n.day !== todayKey) continue
        var at = Number(n.remindAt) || 0
        if (at <= 0 || at < startMs || at > endMs) continue
        var f = clamp((at - startMs) / span, 0, 1)
        out.push({
            frac: f,
            kind: "reminder",
            past: Boolean(n.fired || at <= nowMs),
            label: String(n.text || ""),
            clock: formatFrac(f, twelveHour)
        })
    }
    var listT = Array.isArray(timers) ? timers : []
    for (var j = 0; j < listT.length; j++) {
        var t = listT[j]
        if (!t || (t.pausedLeft !== null && t.pausedLeft !== undefined)) continue
        var endAt = Number(t.endsAt) || 0
        if (endAt <= nowMs || endAt > endMs) continue
        var tf = clamp((endAt - startMs) / span, 0, 1)
        out.push({
            frac: tf,
            fromFrac: nowFrac,
            kind: "timer",
            past: false,
            label: String(t.label || "Timer"),
            clock: formatFrac(tf, twelveHour)
        })
    }
    out.sort(function (a, b) { return a.frac - b.frac })
    return out
}

// Visible 1h / 3h / 6h·18h / 12h tick positions in chassis-local X coordinates.
function hourTicks(winW, sx, width, lo, hi, twelveHour) {
    var w = Math.max(1, Number(winW) || 1)
    var left = Math.max(0, lo !== undefined ? lo : 0)
    var right = Math.min(width, hi !== undefined ? hi : width)
    var out = []
    for (var h = 0; h <= 24; h++) {
        var x = (h / 24) * w - sx
        if (x < left || x > right) continue
        var tier = h === 12 ? "noon" : (h % 6 === 0 ? "cardinal" : (h % 3 === 0 ? "mid" : "minor"))
        var hMod = h % 24
        var label = !twelveHour
            ? (pad2(hMod) + ":00")
            : (hMod === 0 ? "12 AM" : hMod === 12 ? "12 PM" : (hMod > 12 ? (hMod - 12) + " PM" : hMod + " AM"))
        out.push({ hour: h, x: x, tier: tier, label: label })
    }
    return out
}

// Scans the already-traced path in ctx once per shape change to map X -> inner edge Y.
function sampleContour(ctx, width, height, fromTop, inset, step) {
    var st = Math.max(1, Number(step) || 2)
    var w = Math.max(1, Math.ceil(width))
    var h = Math.max(1, Math.ceil(height))
    var ins = Math.max(0, Number(inset) || 0)
    var minSpan = Math.max(2, ins * 1.2)
    var ys = []
    for (var x = 0.5; x < w; x += st) {
        var first = -1
        var last = -1
        if (fromTop) {
            for (var y = 0; y < h; y++) {
                if (ctx.isPointInPath(x, y)) {
                    if (first < 0) first = y
                    last = y
                } else if (first >= 0) break
            }
        } else {
            for (var y2 = h - 1; y2 >= 0; y2--) {
                if (ctx.isPointInPath(x, y2)) {
                    if (last < 0) last = y2
                    first = y2
                } else if (last >= 0) break
            }
        }
        var span = (first >= 0 && last >= first) ? (last - first + 1) : 0
        if (span < minSpan) ys.push(NaN)
        else ys.push(fromTop ? Math.min(first + ins, (first + last) * 0.5) : Math.max(last - ins, (first + last) * 0.5))
    }
    return { step: st, width: w, ys: ys }
}

// The same table straight from the outline's text ("M L Q C Z", absolute, as Geometry.path writes it), without asking a
// canvas about every pixel: the bar's shape changes on every frame while a panel opens out of a notch. null: a command
// it does not know (sampleContour does those).
function contourFromPath(path, width, height, fromTop, inset, step) {
    var st = Math.max(1, Number(step) || 2)
    var w = Math.max(1, Math.ceil(width)), h = Math.max(1, Math.ceil(height))
    var ins = Math.max(0, Number(inset) || 0), minSpan = Math.max(2, ins * 1.2)
    var n = Math.ceil((w - 0.5) / st), near = new Array(n), next = new Array(n)      // the two crossings nearest the bar's free edge
    var sign = fromTop ? 1 : -1
    for (var q = 0; q < n; q++) { near[q] = Infinity; next[q] = Infinity }
    var t = String(path || "").trim().split(/[\s,]+/), i = 0
    var cx = 0, cy = 0, mx = 0, my = 0
    function edge(x0, y0, x1, y1) {
        if (x0 === x1) return
        var a = Math.min(x0, x1), b = Math.max(x0, x1)
        for (var k = Math.max(0, Math.ceil((a - 0.5) / st)); k < n; k++) {
            var x = 0.5 + k * st
            if (x < a) continue
            if (x >= b) break                          // half-open, so a shared corner counts once
            var y = sign * (y0 + (y1 - y0) * (x - x0) / (x1 - x0))
            if (y < near[k]) { next[k] = near[k]; near[k] = y } else if (y < next[k]) next[k] = y
        }
    }
    function to(x, y) { edge(cx, cy, x, y); cx = x; cy = y }
    while (i < t.length) {
        var op = t[i++]
        if (op === "M") { cx = mx = +t[i++]; cy = my = +t[i++] }
        else if (op === "L") to(+t[i++], +t[i++])
        else if (op === "Q" || op === "C") {
            var x0 = cx, y0 = cy, c = op === "C"
            var ax = +t[i++], ay = +t[i++], bx = c ? +t[i++] : 0, by = c ? +t[i++] : 0, ex = +t[i++], ey = +t[i++]
            for (var s = 1; s <= 8; s++) {
                var u = s / 8, v = 1 - u
                if (c) to(v * v * v * x0 + 3 * v * v * u * ax + 3 * v * u * u * bx + u * u * u * ex, v * v * v * y0 + 3 * v * v * u * ay + 3 * v * u * u * by + u * u * u * ey)
                else to(v * v * x0 + 2 * v * u * ax + u * u * ex, v * v * y0 + 2 * v * u * ay + u * u * ey)
            }
        }
        else if (op === "Z") to(mx, my)
        else return null
    }
    var ys = []
    for (var j = 0; j < n; j++) {
        if (next[j] === Infinity) { ys.push(NaN); continue }
        var a0 = sign * near[j], b0 = sign * next[j]
        var first = Math.max(0, Math.ceil(Math.min(a0, b0))), last = Math.min(h - 1, Math.floor(Math.max(a0, b0)))
        if (last - first + 1 < minSpan) ys.push(NaN)
        else ys.push(fromTop ? Math.min(first + ins, (first + last) * 0.5) : Math.max(last - ins, (first + last) * 0.5))
    }
    return { step: st, width: w, ys: ys }
}

// The contour as runs of points to stroke in one go, up to x = end: { m, pts: [x, y, …] }; m = visibility(xa, xb), equal
// all along a run (the fades at the tips and at an open mouth come out as short runs). Gaps and steps over 5 px break it.
function contourRuns(table, end, visibility) {
    var out = [], run = null
    if (!table || !table.ys) return out
    var ys = table.ys, st = table.step
    for (var i = 0; i < ys.length - 1; i++) {
        var x0 = i * st + 0.5, x1 = x0 + st, y0 = ys[i], y1 = ys[i + 1]
        if (x0 >= end) break
        if (!isFinite(y0) || !isFinite(y1) || Math.abs(y1 - y0) > 5) { run = null; continue }
        if (x1 > end) { y1 = y0 + (y1 - y0) * (end - x0) / st; x1 = end }
        var m = visibility(x0, x1)
        if (m <= 0.02) { run = null; continue }
        if (!run || run.m !== m) { run = { m: m, pts: [x0, y0] }; out.push(run) }
        var p = run.pts, e = p.length
        if (e >= 4 && y1 === y0 && p[e - 3] === y0) p[e - 2] = x1      // still level: lengthen the last line
        else p.push(x1, y1)
    }
    return out
}

function contourY(table, x, fallback) {
    if (!table || !table.ys || table.ys.length === 0) return fallback
    var ys = table.ys
    var f = clamp(x, 0, table.width) / table.step
    var i0 = clamp(Math.floor(f), 0, ys.length - 1)
    var i1 = Math.min(ys.length - 1, i0 + 1)
    var a = ys[i0], b = ys[i1]
    var aOk = isFinite(a), bOk = isFinite(b)
    if (aOk && bOk) return a + (b - a) * clamp(f - i0, 0, 1)
    if (aOk) return a
    if (bOk) return b
    for (var d = 1; d <= 4; d++) {
        if (i0 - d >= 0 && isFinite(ys[i0 - d])) return ys[i0 - d]
        if (i1 + d < ys.length && isFinite(ys[i1 + d])) return ys[i1 + d]
    }
    return fallback
}

// Smoothstep 0..1 mask so contour rails & ticks dissolve cleanly at an open popout mouth.
function mouthMask(x, cut, fadePx) {
    if (!cut || !(cut.x2 > cut.x1)) return 1
    if (x >= cut.x1 && x <= cut.x2) return 0
    var fade = Math.max(1, Number(fadePx) || 10)
    var dist = x < cut.x1 ? (cut.x1 - x) : (x - cut.x2)
    if (dist >= fade) return 1
    var t = dist / fade
    return t * t * (3 - 2 * t)
}

function nearestMarker(markers, winW, sx, localX, hitPx) {
    if (!markers || !markers.length) return null
    var w = Math.max(1, Number(winW) || 1)
    var limit = Math.max(1, Number(hitPx) || 9)
    var best = null
    var bestD = limit + 0.001
    for (var i = 0; i < markers.length; i++) {
        var m = markers[i]
        var mx = m.frac * w - sx
        var d = Math.abs(mx - localX)
        if (d <= limit && d < bestD) { bestD = d; best = m }
    }
    return best
}
