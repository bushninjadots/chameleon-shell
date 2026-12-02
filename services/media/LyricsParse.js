.pragma library

// LyricsParse — LRC text -> timed lines, and which line is sung at a position (services/LyricsService.qml).
// Pure; checked by tools/lyrics-check.mjs.

// "[01:02.34]text" (several stamps per line allowed, [offset:±ms] honoured) -> [{ t: seconds, text }], sorted
function parseLrc(text) {
    var out = []
    var offset = 0
    String(text || "").split(/\r?\n/).forEach(function (raw) {
        var off = raw.match(/^\[offset:\s*([+-]?\d+)\]/i)
        if (off) { offset = Number(off[1]) / 1000; return }
        var stamps = []
        var rest = raw
        var m
        while ((m = rest.match(/^\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]/))) {
            var frac = m[3] ? Number(m[3]) / Math.pow(10, m[3].length) : 0
            stamps.push(Number(m[1]) * 60 + Number(m[2]) + frac)
            rest = rest.slice(m[0].length)
        }
        if (!stamps.length) return
        var words = rest.replace(/<\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?>/g, "").trim()
        stamps.forEach(function (t) { out.push({ t: Math.max(0, t - offset), text: words }) })
    })
    out.sort(function (a, b) { return a.t - b.t })
    return out
}

// index of the line sung at `pos` seconds (-1 before the first line)
function lineAt(lines, pos) {
    var lo = 0, hi = (lines || []).length - 1, ans = -1
    while (lo <= hi) {
        var mid = (lo + hi) >> 1
        if (lines[mid].t <= pos) { ans = mid; lo = mid + 1 } else hi = mid - 1
    }
    return ans
}

// tools/lyrics-fetch.py output -> { synced: [{t,text}], plain: [string], none: bool }
function parseFetch(json) {
    var j
    try { j = JSON.parse(String(json || "").trim()) } catch (e) { return { synced: [], plain: [], none: true } }
    if (!j || j.none) return { synced: [], plain: [], none: true }
    var synced = parseLrc(j.synced || "")
    var plain = String(j.plain || "").split(/\r?\n/)
    return { synced: synced, plain: plain, none: synced.length === 0 && !String(j.plain || "").trim() }
}
