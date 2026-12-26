.pragma library

// WeekRules — the history behind the Your week widget (services/WeekService.qml): how long each game ran and each artist
// played, day by day. Pure: tools/week-check.mjs.
//   days: { "2026-12-26": { g: [[game id, name, seconds]], m: [[artist, seconds, cover]], s: [[song, artist, seconds, album, plays]] } }

var KEEP = 27 * 7                        // days
var MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
var DAYS = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

function _two(n) { return (n < 10 ? "0" : "") + n }
function key(d) { return d.getFullYear() + "-" + _two(d.getMonth() + 1) + "-" + _two(d.getDate()) }
function dayIndex(d) { return (d.getDay() + 6) % 7 }
// the Monday of the week `back` weeks before the one of d, at noon: an hour more or less in spring and autumn changes nothing
function monday(d, back) { return new Date(d.getFullYear(), d.getMonth(), d.getDate() - dayIndex(d) - 7 * (back || 0), 12) }
function keys(d, back) {
    var m = monday(d, back), out = []
    for (var i = 0; i < 7; i++) out.push(key(new Date(m.getFullYear(), m.getMonth(), m.getDate() + i, 12)))
    return out
}

function _secs(v) { return typeof v === "number" && isFinite(v) && v > 0 ? Math.min(86400, v) : 0 }
function _text(v) { return typeof v === "string" ? v.slice(0, 300) : "" }
function _isDay(k) { return /^\d{4}-\d\d-\d\d$/.test(k) }

// what the file may hold; null: it is not a history, and must not be written over
function parse(raw) {
    var d
    try { d = JSON.parse(raw) } catch (e) { return null }
    if (!d || typeof d !== "object" || !d.days || typeof d.days !== "object" || Array.isArray(d.days)) return null
    var out = {}
    Object.keys(d.days).filter(_isDay).forEach(function (k) {
        var day = d.days[k] || {}
        out[k] = {
            g: (Array.isArray(day.g) ? day.g : []).filter(function (r) { return Array.isArray(r) && _text(r[0]) && _secs(r[2]) }).map(function (r) { return [_text(r[0]), _text(r[1]) || _text(r[0]), _secs(r[2])] }),
            m: (Array.isArray(day.m) ? day.m : []).filter(function (r) { return Array.isArray(r) && _text(r[0]) && _secs(r[1]) }).map(function (r) { return [_text(r[0]), _secs(r[1]), typeof r[2] === "string" && r[2].length < 2000 ? r[2] : ""] }),
            s: (Array.isArray(day.s) ? day.s : []).filter(function (r) { return Array.isArray(r) && _text(r[0]) && _secs(r[2]) }).map(function (r) { return [_text(r[0]), _text(r[1]), _secs(r[2]), _text(r[3]), Math.floor(_secs(r[4]))] })
        }
    })
    return out
}

function _changed(days, k, part, list) {
    var day = days[k] || { g: [], m: [], s: [] }, out = Object.assign({}, days)
    out[k] = Object.assign({}, day)
    out[k][part] = list
    return out
}
function addGame(days, k, id, name, secs) {
    var found = false, list = ((days[k] || {}).g || []).map(function (r) { if (r[0] !== id) return r; found = true; return [id, name || r[1], r[2] + secs] })
    return _changed(days, k, "g", found ? list : list.concat([[id, name || id, secs]]))
}
function addMusic(days, k, artist, art, secs) {
    var low = artist.toLowerCase(), found = false
    var list = ((days[k] || {}).m || []).map(function (r) { if (r[0].toLowerCase() !== low) return r; found = true; return [r[0], r[1] + secs, art || r[2]] })
    return _changed(days, k, "m", found ? list : list.concat([[artist, secs, art || ""]]))
}
// the songs of a day, for what may be told about them later; a day keeps its first 400
function addSong(days, k, title, artist, secs, album, plays) {
    var found = false, had = (days[k] || {}).s || [], list = had.map(function (r) { if (r[0] !== title || r[1] !== artist) return r; found = true; return [title, artist, r[2] + secs, album || r[3], r[4] + plays] })
    return !found && had.length >= 400 ? days : _changed(days, k, "s", found ? list : list.concat([[title, artist, secs, album || "", plays]]))
}
// a song counts as played once half of it was heard; on repeat, once more for every length of it. A pause changes nothing
//   turn: { id, heard } of the song so far, or null · length: seconds, 0 when the player gives none (then four minutes)
//   -> { turn, plays: how many the new seconds add }
function playing(turn, id, secs, length) {
    var before = turn && turn.id === id ? turn.heard : 0, whole = length > 0 ? length : 240
    var count = function (heard) { return Math.floor(heard / whole + 0.5) }
    return { turn: { id: id, heard: before + secs }, plays: count(before + secs) - count(before) }
}
function prune(days, today) {
    var last = key(new Date(today.getFullYear(), today.getMonth(), today.getDate() - KEEP, 12)), out = {}
    Object.keys(days).forEach(function (k) { if (k > last) out[k] = days[k] })
    return out
}

function _sum(list, at) { return list.reduce(function (n, r) { return n + r[at] }, 0) }
// some days together -> { games: [{ id, name, secs }], artists: [{ name, secs, art }] (most first), game, music (seconds) }
function total(days, wanted) {
    var g = {}, m = {}
    wanted.forEach(function (k) {                    // the "." keeps a game or artist called __proto__ an ordinary name
        ((days[k] || {}).g || []).forEach(function (r) { var e = g["." + r[0]] || (g["." + r[0]] = { id: r[0], name: r[1], secs: 0 }); e.secs += r[2]; e.name = r[1] });
        ((days[k] || {}).m || []).forEach(function (r) { var n = "." + r[0].toLowerCase(), e = m[n] || (m[n] = { name: r[0], secs: 0, art: "" }); e.secs += r[1]; e.art = r[2] || e.art })
    })
    var most = function (o) { return Object.keys(o).map(function (k) { return o[k] }).sort(function (a, b) { return b.secs - a.secs || a.name.localeCompare(b.name) }) }
    var games = most(g), artists = most(m)
    return { games: games, artists: artists, game: games.reduce(function (n, x) { return n + x.secs }, 0), music: artists.reduce(function (n, x) { return n + x.secs }, 0) }
}
// the longest day there is, in seconds: every week is drawn to the same measure
function peak(days, part) { return Object.keys(days).reduce(function (n, k) { return Math.max(n, part === "g" ? _sum(days[k].g, 2) : _sum(days[k].m, 1)) }, 0) }
// how many weeks one can look back
function weeksBack(days, today) {
    var first = Object.keys(days).filter(function (k) { return days[k].g.length || days[k].m.length }).sort()[0]
    if (!first) return 0
    var p = first.split("-"), a = monday(new Date(+p[0], +p[1] - 1, +p[2], 12)), b = monday(today)
    return Math.max(0, Math.round((b - a) / 604800000))
}

// ── words ──
function minutes(secs) { return Math.floor(secs / 60 + 0.001) }
function time(secs) { var m = minutes(secs), h = Math.floor(m / 60); return !h ? m + " min" : m % 60 ? h + " h " + m % 60 + " min" : h + " h" }
function label(today, back) {
    if (!back) return "This week"
    if (back === 1) return "Last week"
    var a = monday(today, back), b = new Date(a.getFullYear(), a.getMonth(), a.getDate() + 6, 12), same = a.getMonth() === b.getMonth()
    return a.getDate() + (same ? "" : " " + MONTHS[a.getMonth()]) + " to " + b.getDate() + " " + MONTHS[b.getMonth()]
}
// beside the big number. A week that is not over is only called "more" once it is; before that the last one is simply named
function versus(secs, before, back) {
    if (minutes(before) < 1) return ""
    var d = minutes(secs) - minutes(before)
    if (!back && d < 0) return time(before) + " last week"
    var than = back ? "the week before" : "last week"
    return d === 0 ? "the same as " + than : time(Math.abs(d) * 60) + (d > 0 ? " more than " : " less than ") + than
}
