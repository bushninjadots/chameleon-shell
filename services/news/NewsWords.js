.pragma library

// NewsWords — what the pop-up of the spoken news makes of a sentence (services/NewsVoice.qml): the loudness and the words that
// tools/news-say.py sends as it starts, in groups short enough to read along. Pure: tools/news-voice-check.mjs.

var LOOKS = ["edge", "split", "words", "eclipse", "pill", "off"]
var BANDS = 9, RATE = 50              // 8 bands from low to high, then all of them together; 50 times a second

// "SAY {…}": { n, i, secs, b, words: [{ t, w }], from, to }. from and to: how far in its line the sentence starts and ends. null = something else
function sentence(l) {
    if (String(l).slice(0, 4) !== "SAY ") return null
    var o
    try { o = JSON.parse(String(l).slice(4)) } catch (e) { return null }
    if (!o || typeof o.b !== "string" || !Array.isArray(o.w)) return null
    var num = function (v, d) { return isFinite(Number(v)) ? Number(v) : d }
    return { n: num(o.n, 0), i: num(o.i, 0), secs: Math.max(0.1, num(o.secs, 1)), b: o.b, from: num(o.from, 0), to: num(o.to, 1),
        words: shown(o.w.filter(function (p) { return Array.isArray(p) && isFinite(Number(p[0])) }).map(function (p) { return { t: Number(p[0]), w: String(p[1]) } })) }
}
// the voice is told how a thing sounds (NewsLines.spoken and sounded); here it is written as it was
function shown(words) {
    var out = []
    for (var i = 0; i < words.length; i++) {
        var w = words[i].w, a = words[i + 1] ? words[i + 1].w : "", b = words[i + 2] ? words[i + 2].w : ""
        var end = function (s) { return (/[,.!?;:…]+$/.exec(s) || [""])[0] }
        if (out.length && w === "plus" && /^plus[,.!?;:…]*$/.test(a)) { out[out.length - 1].w += "++" + end(a); i++; continue }
        if (w === "and" && a === "so" && /^on[,.!?;:…]*$/.test(b)) { out.push({ t: words[i].t, w: "etc." }); i += 2; continue }
        out.push({ t: words[i].t, w: w.replace(/\bHyperland\b/g, "Hyprland") })
    }
    return out
}
// loudness 0..1 of band k (8 = all) at second t
function level(b, t, k) {
    var f = t * RATE, i = Math.floor(f), q = f - i, at = i * BANDS + k
    if (!b || !(f >= 0) || at + BANDS >= b.length) return 0
    return Math.max(0, Math.min(1, ((b.charCodeAt(at) - 48) * (1 - q) + (b.charCodeAt(at + BANDS) - 48) * q) / 63))
}
function soft(b, t, k) { return (level(b, t, k) * 2 + level(b, t + 0.02, k) * 2 + level(b, t - 0.02, k) * 2 + level(b, t - 0.04, k) + level(b, t - 0.06, k)) / 8 }

// words that are read together: at most `most` characters, and a new group after a full stop. [{ t, words, text }]
function groups(words, most) {
    var out = [], c = null
    for (var i = 0; i < (words || []).length; i++) {
        var w = words[i]
        if (!c || c.text.length + w.w.length + 1 > most || /[.?!…]["”']?$/.test(c.text)) out.push(c = { t: w.t, words: [], text: "" })
        c.words.push(w)
        c.text += (c.text ? " " : "") + w.w
    }
    return out
}
// the one that is being said at second t; a little early, so the eye is there when the ear is
function groupAt(gs, t) {
    var k = -1
    for (var i = 0; i < (gs || []).length && (gs[i].t <= t || i === 0); i++) k = i
    return k
}
function smooth(a, b, x) { var k = Math.max(0, Math.min(1, (x - a) / (b - a))); return k * k * (3 - 2 * k) }
