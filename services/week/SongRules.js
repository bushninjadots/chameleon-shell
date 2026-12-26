.pragma library

// SongRules — how often each song was played, read out of the history of services/WeekService.qml (its shape: WeekRules.js).
// For the Your songs and the Artist wiki widget. Pure: tools/song-widgets-check.mjs.

var MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

function _two(n) { return (n < 10 ? "0" : "") + n }
function _date(k) { var p = k.split("-"); return new Date(+p[0], +p[1] - 1, +p[2], 12) }
function _key(d) { return d.getFullYear() + "-" + _two(d.getMonth() + 1) + "-" + _two(d.getDate()) }
function _shift(k, n) { var d = _date(k); return _key(new Date(d.getFullYear(), d.getMonth(), d.getDate() + n, 12)) }

function first(days) { return Object.keys(days).filter(function (k) { return (days[k].s || []).length > 0 }).sort()[0] || "" }
function has(days) { return Object.keys(days).some(function (k) { return (days[k].s || []).some(function (r) { return r[4] > 0 }) }) }

// the days from a to b, both in -> [{ title, artist, album, plays, secs }], most played first; only songs that were played
function top(days, a, b) {
    var by = {}
    Object.keys(days).sort().forEach(function (k) {
        if (k < a || k > b) return
        ;(days[k].s || []).forEach(function (r) {
            var n = r[0] + "\n" + r[1], e = by[n] || (by[n] = { title: r[0], artist: r[1], album: "", plays: 0, secs: 0 })
            e.plays += r[4] || 0; e.secs += r[2]; e.album = r[3] || e.album
        })
    })
    return Object.keys(by).map(function (n) { return by[n] }).filter(function (e) { return e.plays > 0 })
        .sort(function (x, y) { return y.plays - x.plays || y.secs - x.secs || x.title.localeCompare(y.title) })
}
function sum(list) { return list.reduce(function (n, e) { return n + e.plays }, 0) }

// which days a view is about. span: w (this week from Monday; last week while this one has nothing yet) | m (four weeks) | a (all there is)
function range(days, span, today, weekday) {
    if (span === "a") return { a: first(days) || today, b: today, label: "since " + date(first(days) || today, today) }
    if (span === "m") return { a: _shift(today, -27), b: today, label: "in the last four weeks" }
    var monday = _shift(today, -weekday)
    if (!top(days, monday, today).length && top(days, _shift(monday, -7), _shift(monday, -1)).length) return { a: _shift(monday, -7), b: _shift(monday, -1), label: "last week" }
    return { a: monday, b: today, label: "this week" }
}
// how many of the songs in a list were never heard before day a (0 while the history itself is that young)
function fresh(days, list, a) {
    var old = {}, any = false
    Object.keys(days).forEach(function (k) { if (k < a) (days[k].s || []).forEach(function (r) { old[r[0] + "\n" + r[1]] = any = true }) })
    return !any ? 0 : list.filter(function (e) { return !old[e.title + "\n" + e.artist] }).length
}
// one song over everything kept: weeks holds its plays in each of the last ten weeks, this one last
function song(days, title, artist, today, weekday) {
    var out = { title: title, artist: artist, album: "", plays: 0, best: 0, first: "", weeks: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] }, monday = _date(_shift(today, -weekday))
    Object.keys(days).sort().forEach(function (k) {
        (days[k].s || []).forEach(function (r) {
            if (r[0] !== title || r[1] !== artist) return
            var n = r[4] || 0, back = Math.ceil((monday - _date(k)) / 604800000 - 0.02)
            out.first = out.first || k; out.album = r[3] || out.album; out.plays += n; out.best = Math.max(out.best, n)
            if (back < 10) out.weeks[9 - Math.max(0, back)] += n
        })
    })
    return out
}
function byArtist(days, name) {
    var low = String(name).toLowerCase()
    return Object.keys(days).reduce(function (n, k) { return n + (days[k].s || []).reduce(function (m, r) { return m + (r[1].toLowerCase() === low ? r[4] || 0 : 0) }, 0) }, 0)
}
// what was heard last, as far as the history tells: the newest entry of the newest day
function last(days) {
    var k = Object.keys(days).filter(function (k) { return (days[k].s || []).length > 0 }).sort().pop()
    if (!k) return null
    var r = days[k].s[days[k].s.length - 1]
    return { title: r[0], artist: r[1], album: r[3] || "" }
}

// ── words ──
function plays(n) { return n + (n === 1 ? " play" : " plays") }
function date(k, today) {
    if (k === today) return "today"
    var d = _date(k), y = d.getFullYear() !== _date(today).getFullYear()
    return d.getDate() + " " + MONTHS[d.getMonth()] + (y ? " " + d.getFullYear() : "")
}
// a song heard on the very first days that are kept may be older than the history
function heard(days, song, today, keep) {
    if (!song.first) return "today"
    var f = first(days)
    return song.first <= _shift(f, 6) && f <= _shift(today, 7 - keep) ? "months ago" : date(song.first, today)
}
