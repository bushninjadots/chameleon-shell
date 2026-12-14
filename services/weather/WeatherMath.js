.pragma library
// WeatherMath — pure helpers for WeatherService / the weather bar module + popout. WMO weather codes (Open-Meteo)
// -> one of eight kinds, a plain label and a LineIcon name; temperature / time formatting; the 7-day range bar.
// Checked by tools/weather-check.mjs.

function kind(code) {
    if (code === null || code === undefined || code === "") return "unknown"
    var c = Number(code)
    if (!isFinite(c)) return "unknown"
    if (c === 0 || c === 1) return "clear"
    if (c === 2) return "partly"
    if (c === 3) return "cloud"
    if (c === 45 || c === 48) return "fog"
    if (c >= 51 && c <= 57) return "drizzle"
    if ((c >= 61 && c <= 67) || (c >= 80 && c <= 82)) return "rain"
    if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "snow"
    if (c >= 95 && c <= 99) return "storm"
    return "unknown"
}

var labels = { clear: "Clear", partly: "Partly cloudy", cloud: "Overcast", fog: "Fog", drizzle: "Drizzle",
               rain: "Rain", snow: "Snow", storm: "Thunderstorm", unknown: "—" }
function label(code) {
    var c = Number(code)
    if (c === 1) return "Mostly clear"
    if (c >= 80 && c <= 82) return "Showers"
    if (c === 85 || c === 86) return "Snow showers"
    return labels[kind(code)]
}

// LineIcon names; a clear or partly sky at night shows the moon
function icon(code, isDay) {
    var k = kind(code)
    if (k === "clear") return isDay === false ? "moon" : "sun"
    if (k === "partly") return isDay === false ? "moon" : "partly"
    if (k === "drizzle") return "rain"
    if (k === "unknown") return "cloud"
    return k
}

// a fault-tone condition (amber + [!]): thunderstorms only
function severe(code) { return kind(code) === "storm" }

function temp(v) {
    var n = Number(v)
    if (v === null || v === undefined || !isFinite(n)) return "--°"
    var r = Math.round(n)
    return (r === 0 ? 0 : r) + "°"
}

// "2026-12-14T19:00" -> "19"  (24 h) / "7P" (12 h)
function hour(iso, twelve) {
    var m = /T(\d{2}):/.exec(String(iso || ""))
    if (!m) return ""
    var h = Number(m[1])
    if (!twelve) return m[1]
    return (h % 12 === 0 ? 12 : h % 12) + (h < 12 ? "A" : "P")
}
// "2026-12-14T08:31" -> "08:31"
function clock(iso) {
    var m = /T(\d{2}:\d{2})/.exec(String(iso || ""))
    return m ? m[1] : "--:--"
}
// "2026-12-15" -> "TUE"; index 0 -> "TODAY"
var dayNames = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
function dayName(date, index) {
    if (index === 0) return "TODAY"
    var p = String(date || "").split("-")
    if (p.length !== 3) return ""
    return dayNames[new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2])).getDay()]
}

// the week's span for the range bars: { lo, hi } over every day's min / max
function weekSpan(days) {
    var lo = Infinity, hi = -Infinity
    for (var i = 0; i < (days || []).length; i++) {
        var a = Number(days[i].min), b = Number(days[i].max)
        if (isFinite(a)) lo = Math.min(lo, a)
        if (isFinite(b)) hi = Math.max(hi, b)
    }
    if (!isFinite(lo) || !isFinite(hi)) return { lo: 0, hi: 1 }
    if (hi - lo < 1) hi = lo + 1
    return { lo: lo, hi: hi }
}
// one day's bar inside the week span, as fractions of the track: { x, w }
function rangeBar(day, span) {
    var a = Number(day.min), b = Number(day.max), s = span.hi - span.lo
    if (!isFinite(a) || !isFinite(b) || s <= 0) return { x: 0, w: 0 }
    var x = Math.max(0, Math.min(1, (a - span.lo) / s)), x2 = Math.max(0, Math.min(1, (b - span.lo) / s))
    return { x: x, w: Math.max(0.04, x2 - x) }
}

// UV index -> word
function uvWord(uv) {
    if (uv === null || uv === undefined) return "--"
    var n = Number(uv)
    if (!isFinite(n)) return "--"
    return Math.round(n) + (n < 3 ? " LOW" : n < 6 ? " MOD" : n < 8 ? " HIGH" : " V.HIGH")
}
