.pragma library

// LyricsParse — LRC text -> timed lines, and which line is sung at a position (services/LyricsService.qml).
// Pure; checked by tools/lyrics-check.mjs.

// "[01:02.34]text" (several stamps per line allowed, [offset:±ms] honoured) -> [{ t: seconds, text }], sorted
function parseLrc(text) {
    var out = []
    var tag = String(text || "").match(/^\s*\[offset:\s*([+-]?\d+)\s*\]/im)      // wherever it stands, it is about every line
    var offset = tag ? Number(tag[1]) / 1000 : 0
    String(text || "").split(/\r?\n/).forEach(function (raw) {
        var stamps = []
        var rest = raw.trim()
        var m
        while ((m = rest.match(/^\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]/))) {
            var frac = m[3] ? Number(m[3]) / Math.pow(10, m[3].length) : 0
            stamps.push(Number(m[1]) * 60 + Number(m[2]) + frac)
            rest = rest.slice(m[0].length).replace(/^\s+(?=\[\d)/, "")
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

// ms until the line after `index` is due at `pos`; at most a second, so a corrected clock is noticed
function dueIn(lines, index, pos, rate) {
    var next = (lines || [])[index + 1]
    return next ? Math.max(10, Math.min(1000, Math.ceil((next.t - pos) / (Number(rate) || 1) * 1000))) : 1000
}

// The words to show at line `index`. A blank line shorter than `rest` seconds keeps the words before it up.
function sung(lines, index, length, rest) {
    var list = lines || []
    if (index < 0 || index >= list.length) return ""
    var words = function (i) { return String(list[i].text || "").trim() }
    if (words(index)) return list[index].text
    var from = index, to = index
    while (from > 0 && !words(from - 1)) from--
    while (to + 1 < list.length && !words(to + 1)) to++
    var until = to + 1 < list.length ? list[to + 1].t : (length || list[from].t + rest)
    return from > 0 && until - list[from].t < rest ? list[from - 1].text : ""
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

// What a display of the lyrics steps through: [{ t, text, from }], from = the line's place in `lines`. A blank line is a
// rest only when it lasts `rest` seconds or more, otherwise the words before it stay up; a late first line gets one too.
function steps(lines, length, rest) {
    var out = []
    var list = lines || []
    var min = rest || 4
    if (list.length && list[0].t >= min) out.push({ t: 0, text: "", from: -1 })
    for (var i = 0; i < list.length; i++) {
        var blank = !String(list[i].text || "").trim()
        if (blank) {
            var end = i
            while (end + 1 < list.length && !String(list[end + 1].text || "").trim()) end++
            var until = end + 1 < list.length ? list[end + 1].t : (length || list[i].t + min)
            if (until - list[i].t >= min && !(out.length && out[out.length - 1].text === "")) out.push({ t: list[i].t, text: "", from: i })
            i = end
        } else out.push({ t: list[i].t, text: list[i].text, from: i })
    }
    return out
}

// how far (0..1) step `i` has run at `pos`
function through(list, i, pos, length) {
    if (!list || i < 0 || i >= list.length) return 0
    var end = i + 1 < list.length ? list[i + 1].t : Math.max(length || 0, list[i].t + 1)
    return end > list[i].t ? Math.max(0, Math.min(1, (pos - list[i].t) / (end - list[i].t))) : 1
}

// Songs whose words run early or late: { song: seconds }, positive = the words come later. Only songs that were moved are
// kept, the newest `max` of them; back at 0 a song is forgotten.
function nudged(map, song, seconds, max) {
    var out = {}
    var keys = Object.keys(map || {}).filter(function (k) { return k !== song && isFinite(Number(map[k])) })
    keys.slice(-Math.max(0, (max || 200) - 1)).forEach(function (k) { out[k] = Number(map[k]) })
    var v = Math.round(Math.max(-5, Math.min(5, Number(seconds) || 0)) * 4) / 4
    if (song && v) out[song] = v
    return out
}
