.pragma library

// WikiLayout — where everything stands in the Artist wiki widget (modules/widgets/WikiWidget.qml), from its size alone.
// Also what its facts say. Pure: tools/song-widgets-check.mjs.

var LINE = 1.35

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

// look: page | short | records -> { meta, line, pic: the picture's side, x, w: the words beside it, name: size of the name,
//   tabs: y | -1, body: { y, h } | null, foot: y | -1, records: { y, h, size } | null }
function plan(look, W, H, o) {
    var meta = Math.round(Math.max(o.meta, Math.min(W * 0.024, H * 0.03, 22))), out = { meta: meta, line: meta * LINE, pic: 1, x: 0, w: 1, name: 16, tabs: -1, body: null, foot: -1, records: null }
    if (!(W > 0 && H > 0)) return out
    var pic = clamp(Math.min(W * 0.34, H * 0.38), Math.min(72, H), 380), tab = Math.round(out.line + 14), foot = Math.round(out.line + 10)
    if (look === "page" && H - pic - 10 - tab - 8 - foot >= out.line * 3) {
        out.tabs = Math.round(pic + 10); out.foot = Math.round(H - out.line); out.body = { y: out.tabs + tab + 8, h: Math.round(H - foot) - out.tabs - tab - 8 }
    } else if (look === "records") {
        pic = clamp(Math.min(W * 0.34, H * 0.46), Math.min(64, H), 380)
        var words = out.line * 3 + 14, room = H - pic - 18, size = Math.floor(Math.min(room - words, W * 0.24, 260))
        if (size >= 44) size = Math.floor((W + 14) / Math.ceil((W + 14) / (size + 14))) - 14      // whole covers, 14 apart, none cut off
        if (size >= 30) out.records = { y: Math.round(H - size - words), h: size + words, size: size }
        else pic = Math.min(H, W * 0.34)
    } else pic = Math.min(H, W * (H < 150 ? 0.3 : 0.34))
    out.pic = Math.round(pic)
    out.x = out.pic + Math.round(clamp(W * 0.034, 10, 30)); out.w = Math.max(1, Math.round(W - out.x))
    out.name = Math.round(clamp(Math.min(out.w * 0.13, pic * (look === "short" ? 0.17 : 0.22)), 14, 72))
    return out
}

var KINDS = { Group: "Band", Person: "Solo artist" }
function _year(v) { return String(v || "").slice(0, 4) }
// what is known about an artist (tools/artist-info.py), the most telling line first
function facts(info) {
    var kind = KINDS[info.type] || info.type || "Artist", a = _year(info.begin), b = _year(info.end), out = [info.from ? kind + " from " + info.from : kind]
    if (a) out.push(info.type === "Person" ? (b ? a + " to " + b : "Born in " + a) : b ? a + " to " + b : "Since " + a)
    if ((info.tags || []).length) out.push(info.tags.slice(0, 3).join(", "))
    return out
}
function years(m) { return m.end ? (m.begin && m.begin !== m.end ? m.begin + " to " + m.end : m.end) : m.ended ? "before" : m.begin ? "since " + m.begin : "" }
function norm(s) { return String(s || "").toLowerCase().replace(/[([].*?[)\]]/g, "").replace(/[^\p{L}\p{N}]+/gu, "") }
// which record the album of the song is, or -1
function record(albums, album) { var k = norm(album); return k ? albums.findIndex(function (a) { return norm(a.title) === k }) : -1 }
