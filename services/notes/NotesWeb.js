.pragma library
.import "NotesLogic.js" as N

// NotesWeb — where a note belongs and what it is joined to. The vault is { places: [{ id, name }], at: { note: place }, ties: [[a, b]],
// no: [[a, b]] } (services/NotesVault.qml keeps it in its own file, so notes.json stays as it is): `places` are the projects, Home and
// Misc are always there, a note with no place is in Misc. Two notes are joined by a tie or by [[the other's title]] in the text;
// guesses() are pairs that might belong together, `no` the ones that were cut. Pure; checked by tools/notes-web-check.mjs.

var HOME = "home", MISC = "misc", MAX_PLACES = 40, MAX_TIES = 4000
var LINK = /\[\[([^\[\]\n]+)\]\]/g

function pair(a, b) { return a < b ? a + "|" + b : b + "|" + a }
function empty() { return { version: 1, places: [], at: {}, ties: [], no: [] } }
function placeName(v) { return N.cut(N.oneLine(v), 40) }

// any file content -> a clean vault, or null when it is not one (then the file is never written over)
function clean(raw) {
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return null
    var out = empty(), ids = {}, names = { home: true, misc: true, projects: true }
    ;(Array.isArray(raw.places) ? raw.places : []).forEach(function (p) {
        var name = p && placeName(p.name), key = name && name.toLowerCase()
        if (!name || typeof p.id !== "string" || p.id === "" || p.id === HOME || p.id === MISC || ids[p.id] || names[key] || out.places.length >= MAX_PLACES) return
        ids[p.id] = names[key] = true
        out.places.push({ id: p.id, name: name })
    })
    var at = raw.at && typeof raw.at === "object" ? raw.at : {}
    Object.keys(at).forEach(function (id) { if (at[id] === HOME || ids[at[id]] === true) out.at[id] = at[id] })
    function pairs(list) {
        var seen = {}
        return (Array.isArray(list) ? list : []).filter(function (t) {
            if (!Array.isArray(t) || typeof t[0] !== "string" || typeof t[1] !== "string" || t[0] === "" || t[1] === "" || t[0] === t[1] || seen[pair(t[0], t[1])]) return false
            return seen[pair(t[0], t[1])] = true
        }).map(function (t) { return [t[0], t[1]] }).slice(-MAX_TIES)
    }
    out.ties = pairs(raw.ties)
    out.no = pairs(raw.no)
    return out
}

// ── places ──
function places(v, home, misc) { return [{ id: HOME, name: home || "Home" }].concat((v.places || []).map(function (p) { return { id: p.id, name: p.name, own: true } }), [{ id: MISC, name: misc || "Misc" }]) }
function placeOf(v, id) { return v.at[id] || MISC }
function _with(v, patch) { return Object.assign({}, v, patch) }
function move(v, id, place) {
    var at = Object.assign({}, v.at)
    if (place === MISC) delete at[id]; else at[id] = place
    return _with(v, { at: at })
}
function byName(v, name) { var k = placeName(name).toLowerCase(); return places(v).filter(function (p) { return p.name.toLowerCase() === k })[0] || null }
// -> { vault, id } ; a name that is there already gives that place; id "" when it can't be made
function addPlace(v, name, id) {
    var had = byName(v, name), n = placeName(name)
    if (had) return { vault: v, id: had.id }
    if (n === "" || n.toLowerCase() === "projects" || v.places.length >= MAX_PLACES) return { vault: v, id: "" }
    return { vault: _with(v, { places: v.places.concat([{ id: id, name: n }]) }), id: id }
}
function renamePlace(v, id, name) {
    var n = placeName(name), had = byName(v, name)
    if (n === "" || n.toLowerCase() === "projects" || (had && had.id !== id)) return null
    return _with(v, { places: v.places.map(function (p) { return p.id === id ? { id: id, name: n } : p }) })
}
function dropPlace(v, id) {   // its notes go to Misc
    var at = {}
    Object.keys(v.at).forEach(function (k) { if (v.at[k] !== id) at[k] = v.at[k] })
    return _with(v, { places: v.places.filter(function (p) { return p.id !== id }), at: at })
}
// "buy a tripod #photobook" -> { text, place }: a # word that starts a place's name (2 letters or more); any other # stays a word
function tag(v, line) {
    var s = String(line || ""), re = /(^|\s)#([^\s#]{2,})(?=\s|$)/g, m
    while ((m = re.exec(s))) {
        var k = m[2].toLowerCase().replace(/[-_]/g, ""), all = places(v).map(function (p) { return { id: p.id, k: p.name.toLowerCase().replace(/[\s\-_]/g, "") } })
        var hit = all.filter(function (p) { return p.k === k })[0] || all.filter(function (p) { return p.k.indexOf(k) === 0 })[0]
        if (hit) return { text: (s.slice(0, m.index) + s.slice(m.index + m[0].length)).trim(), place: hit.id }
    }
    return { text: s, place: "" }
}

// ── joined ──
function titles(items) { var m = {}; (items || []).forEach(function (n) { var k = n.text.trim().toLowerCase(); if (k !== "" && !m[k]) m[k] = n.id }); return m }
// the [[ ]] of a text: { from, to, name }, brackets included
function links(text) { var out = [], m, re = new RegExp(LINK.source, "g"); while ((m = re.exec(text))) out.push({ from: m.index, to: m.index + m[0].length, name: m[1] }); return out }
// the words after an open [[ before the cursor, or null
function typing(text, at) { var m = String(text).slice(0, at).match(/\[\[([^\[\]\n]*)$/); return m ? m[1] : null }
function finish(text, at, name) {   // -> { text, at }: that open [[ closed with a name
    var w = typing(text, at), from = at - (w === null ? 0 : w.length), rest = text.slice(at)
    if (rest.indexOf("]]") === 0) rest = rest.slice(2)
    return { text: text.slice(0, from) + name + "]]" + rest, at: from + name.length + 2 }
}
function unlink(text, title) { var k = title.trim().toLowerCase(); return String(text).replace(LINK, function (m, t) { return t.trim().toLowerCase() === k ? t : m }) }
function relink(text, was, now) { var k = was.trim().toLowerCase(); return String(text).replace(LINK, function (m, t) { return t.trim().toLowerCase() === k ? "[[" + now + "]]" : m }) }
function safeTitle(t) { return t.trim() !== "" && !/[\[\]\n]/.test(t) }

// what the graph shows: everything that is still open
function live(items) { return (items || []).filter(function (n) { return !n.done }) }
function edges(items, v) {
    var ids = {}, seen = {}, out = [], names = titles(items)
    items.forEach(function (n) { ids[n.id] = true })
    function put(a, b) { if (!b || a === b || !ids[a] || !ids[b] || seen[pair(a, b)]) return; seen[pair(a, b)] = true; out.push([a, b]) }
    v.ties.forEach(function (t) { put(t[0], t[1]) })
    items.forEach(function (n) { if (n.body.indexOf("[[") >= 0) links(n.body).forEach(function (l) { put(n.id, names[l.name.trim().toLowerCase()]) }) })
    return out
}
function join(v, a, b) { var k = pair(a, b); return _with(v, { ties: v.ties.filter(function (t) { return pair(t[0], t[1]) !== k }).concat([[a, b]]), no: v.no.filter(function (t) { return pair(t[0], t[1]) !== k }) }) }
function cut(v, a, b) { var k = pair(a, b); return _with(v, { ties: v.ties.filter(function (t) { return pair(t[0], t[1]) !== k }), no: v.no.filter(function (t) { return pair(t[0], t[1]) !== k }).concat([[a, b]]) }) }

// ── guesses ──
var COMMON = {}
;("about after again also along another back because been before best between both call could does done down each every find first from gets give goes good have here idea inside into just keep know last left like line list little long look made make many maybe month more morning most much must name need needed needs never next note nothing number once ones only other over part past place right same says should show side small some soon start still such take than that them then there these they thing this those time today tomorrow until very want wants week well were what when where which while will with without work would write written year your " +
  "algo cada como cosa cuando desde donde ella ellos entre esta este esto hace hacer hasta mucho nada otra otro para pero poco porque puede sobre solo tiene todo todos").split(" ").forEach(function (w) { COMMON[w] = true })
function words(s) {
    var out = {}
    ;(String(s).toLowerCase().match(/[^\s\d!-\/:-@\[-`{-~“”‘’«»…–—·]{4,}/g) || []).forEach(function (w) { var k = w.length > 4 ? w.replace(/s$/, "") : w; if (!COMMON[w] && !COMMON[k]) out[k] = true })
    return Object.keys(out)
}
// pairs that might belong together: [a, b, why, word]; why: "names" (one has the other's title in it), "window" (made with the same one),
// "word" (a word few others have). At most `most` for each note, the surest first; never one that is joined or was cut.
function guesses(items, v, joined, most) {
    var not = {}, has = {}, at = {}, score = {}, byWin = {}, max = most || 2
    joined.concat(v.no).forEach(function (t) { not[pair(t[0], t[1])] = true })
    items.forEach(function (n) {
        at[n.id] = n
        words(n.text + " " + n.body).forEach(function (w) { (has["w" + w] = has["w" + w] || []).push(n.id) })
        if (n.src) { var k = n.src.app + "\n" + n.src.title; (byWin[k] = byWin[k] || []).push(n.id) }
    })
    function add(a, b, s, why, word) {
        var k = pair(a, b)
        if (a === b || not[k]) return
        var g = score[k] = score[k] || { a: a, b: b, s: 0, top: 0, why: "", word: "" }
        g.s += s
        if (s > g.top) { g.top = s; g.why = why; g.word = word || "" }
    }
    Object.keys(has).forEach(function (w) {
        var l = has[w]
        if (l.length > 1 && l.length < 5) for (var i = 0; i < l.length; i++) for (var j = i + 1; j < l.length; j++) add(l[i], l[j], 1 / (l.length - 1), "word", w.slice(1))
    })
    Object.keys(byWin).forEach(function (k) { for (var i = 1; i < byWin[k].length; i++) add(byWin[k][i - 1], byWin[k][i], 1.2, "window") })
    items.forEach(function (n) {   // its title in another note: only the notes with the title's rarest word are read
        var t = n.text.trim().toLowerCase(), ws = words(t).map(function (w) { return has["w" + w] || [] }).sort(function (a, b) { return a.length - b.length })
        if (t.length > 7 && ws.length) ws[0].forEach(function (id) { if (id !== n.id && at[id].body.toLowerCase().indexOf(t) >= 0) add(n.id, id, 3, "names") })
    })
    var count = {}
    return Object.keys(score).map(function (k) { return score[k] })
        .filter(function (g) { return g.s >= (placeOf(v, g.a) === placeOf(v, g.b) ? 0.5 : 1) })
        .sort(function (x, y) { return y.s - x.s || (pair(x.a, x.b) < pair(y.a, y.b) ? -1 : 1) })
        .filter(function (g) {
            if ((count[g.a] || 0) >= max || (count[g.b] || 0) >= max) return false
            count[g.a] = (count[g.a] || 0) + 1; count[g.b] = (count[g.b] || 0) + 1
            return true
        }).map(function (g) { return [g.a, g.b, g.why, g.word] })
}
// all of it at once -> { nodes: [{ id, text, todo, place, ties }], edges, guesses, near: { id: [ids] } }
function web(items, v) {
    var list = live(items), e = edges(list, v), near = {}
    list.forEach(function (n) { near[n.id] = [] })
    e.forEach(function (t) { near[t[0]].push(t[1]); near[t[1]].push(t[0]) })
    return { nodes: list.map(function (n) { return { id: n.id, text: N.oneLine(n.text) || N.oneLine(n.body), todo: n.kind === "todo", place: placeOf(v, n.id), ties: near[n.id].length } }), edges: e, guesses: guesses(list, v, e), near: near }
}
