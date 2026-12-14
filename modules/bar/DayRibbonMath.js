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
