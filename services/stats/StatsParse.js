.pragma library

// StatsParse — pure helpers for SystemStats (Bento telemetry): /proc/stat per-core deltas, history rings,
// tools/telemetry-probe.sh output, rate formatting and sparkline points. Checked by tools/stats-check.mjs.

var HISTORY = 60          // samples kept (2 s apart = 2 min)

// /proc/stat -> { all: { total, idle }, cores: [{ total, idle }, …] }
function parseStat(text) {
    var out = { all: null, cores: [] }
    String(text || "").split("\n").forEach(function (line) {
        var m = line.match(/^cpu(\d*)\s+(.*)$/)
        if (!m) return
        var f = m[2].trim().split(/\s+/).map(Number)
        var idle = (f[3] || 0) + (f[4] || 0)
        var total = f.reduce(function (a, b) { return a + (b || 0) }, 0)
        if (m[1] === "") out.all = { total: total, idle: idle }
        else out.cores[Number(m[1])] = { total: total, idle: idle }
    })
    return out
}

function usage(prev, cur) {
    if (!prev || !cur) return -1
    var dt = cur.total - prev.total, di = cur.idle - prev.idle
    return dt > 0 ? Math.max(0, Math.min(1, 1 - di / dt)) : -1
}

function coreUsage(prev, cur) {
    var out = []
    for (var i = 0; i < (cur || []).length; i++) out.push(Math.max(0, usage(prev && prev[i], cur[i])))
    return out
}

// append to a fixed-length history (a new array, so QML bindings see the change)
function push(hist, v, max) {
    var n = max || HISTORY
    var next = (hist || []).concat([Number(v) || 0])
    return next.length > n ? next.slice(next.length - n) : next
}

function parseProbe(text) {
    var j
    try { j = JSON.parse(String(text || "").trim()) } catch (e) { return null }
    if (!j || typeof j !== "object") return null
    var d = j.disk || {}
    return {
        gpu: Number(j.gpu) >= 0 ? Math.min(100, Number(j.gpu)) / 100 : -1,
        mhz: Number(j.mhz) > 0 ? Number(j.mhz) : 0,
        diskUsed: Number(d.used) || 0,
        diskSize: Number(d.size) || 0,
        top: (Array.isArray(j.top) ? j.top : []).filter(function (p) { return p && p.name }).slice(0, 4).map(function (p) {
            return { name: String(p.name), cpu: Number(p.cpu) || 0, mem: Number(p.mem) || 0 }
        })
    }
}

// bytes/s -> "12K" / "3.4M"
function rate(b) {
    var v = Math.max(0, Number(b) || 0)
    if (v >= 1048576) return (v / 1048576).toFixed(1) + "M"
    if (v >= 1024) return Math.round(v / 1024) + "K"
    return Math.round(v) + "B"
}

function gib(b) { return ((Number(b) || 0) / 1073741824).toFixed(1) }

// history -> polyline points across w x h; max <= 0 scales to the history's own peak (at least floor)
function spark(values, w, h, max, floor, fitHistory) {
    var vals = values || []
    if (vals.length < 2) return []
    var top = max > 0 ? max : Math.max(floor || 1e-9, Math.max.apply(null, vals))
    var step = w / ((fitHistory ? vals.length : HISTORY) - 1)
    var x0 = w - step * (vals.length - 1)
    return vals.map(function (v, i) {
        return { x: x0 + step * i, y: h - Math.max(0, Math.min(1, v / top)) * h }
    })
}
