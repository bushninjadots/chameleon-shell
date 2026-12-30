.pragma library
.import "SettingsNav.js" as Nav
.import "SettingsCommon.js" as Common

// SettingsIndex — the runtime registry behind Ctrl+K. Cards register themselves and their sliders register
// a labelled entry, so the index can never drift from the QML the way a hand-written table would.
// Entries: { tab, section, card, label, kind, keywords, item }

var entries = []

function remove(item) {
    const before = entries.length
    entries = entries.filter(e => e.item && e.item !== item && e.cardItem !== item)
    return before !== entries.length
}

function add(e) {
    if (!e || !e.tab || !e.label || !e.item) return false
    for (var i = 0; i < entries.length; i++) if (entries[i].item === e.item) return false
    entries.push(e)
    return true
}

// the entry of a card by its title
function cardEntry(title) {
    for (var i = 0; i < entries.length; i++) if (entries[i].kind === "card" && entries[i].card === title && entries[i].item) return entries[i]
    return null
}

// the built row behind a "module" entry (ModuleFind), once its module is open
function rowOf(label) {
    for (var i = 0; i < entries.length; i++) if (entries[i].kind !== "module" && entries[i].tab === "bar" && entries[i].label === label && entries[i].item) return entries[i]
    return null
}

// the setting a common name leads to (SettingsCommon.js), under that name; null while its page is not loaded. One that is
// hidden now leads to its card, which says why
function commonEntry(c) {
    var r = Nav.resolve(c.at), card = null, row = null
    for (var i = 0; i < entries.length; i++) {
        var e = entries[i]
        if (!e.item || e.card !== c.c || Nav.normTab(e.tab) !== r.tab) continue
        if (e.kind === "card") card = e
        else if (c.l && e.label.indexOf(c.l) === 0) {     // "Edge placement: held by the screen frame" is Edge placement too
            var better = !row || (e.label === c.l) - (row.label === c.l) || (e.item.visible === true) - (row.item.visible === true)
            if (better === true || better > 0) row = e
        }
    }
    var at = row || (c.l ? null : card)
    return at ? { tab: at.tab, section: at.section, card: at.card, label: c.n, kind: at.kind, landsOn: at.label, item: at.item, cardItem: at.cardItem || at.item, common: true, off: c.off || "" } : null
}
function doorEntry(d) { return { tab: "", section: "", card: "", label: d.n, kind: "door", act: d.act, place: d.place || "", item: d } }

// the tab a registered tab id lives under (old ids resolve through SettingsNav)
function tabName(t) { return Nav.tabTitle(t) }
function groupOf(e) { return e.kind === "door" ? (e.place || "Opens it").toUpperCase() : tabName(e.tab) + (e.section ? " › " + Nav.sectionTitle(Nav.normTab(e.tab), e.section) : "") }

// the nearest enclosing SettingsSection id, read at registration
function sectionOf(item) {
    for (var p = item ? item.parent : null; p; p = p.parent) if (typeof p.settingsSection === "string") return p.settingsSection
    return ""
}

// what people type -> the words the settings use. Whole phrases first, then single words (US spellings, synonyms);
// filler words ("change", "turn on") are dropped so "change wallpaper" still finds Wallpaper.
var PHRASES = {
    "hide bar": "auto-hide", "hide the bar": "auto-hide", "dark mode": "light or dark", "light mode": "light or dark",
    "dark theme": "light or dark", "light theme": "light or dark", "rounded corners": "corners", "round corners": "corners",
    "bar position": "edge placement", "second monitor": "monitors", "multiple monitors": "monitors", "lock screen": "screen & lock",
    "screen lock": "screen & lock", "screen saver": "screen & lock", "screensaver": "screen & lock", "tiling": "window layout"
}
var WORDS = {
    color: "colour", colors: "colours", colored: "coloured", gray: "grey", visualizer: "visualiser", visualizers: "visualiser",
    transparency: "opacity", transparent: "opacity", translucent: "opacity", rounding: "corners", rounded: "corners", radius: "corners",
    lockscreen: "screen & lock", idle: "screen & lock", sleep: "suspend", sleeper: "ash figure", demon: "ash figure", cybergirl: "ash figure", smoke: "ash figure", smoking: "ash figure", cigarette: "ash figure", autohide: "auto-hide"
}
var FILLER = { change: 1, set: 1, setting: 1, settings: 1, the: 1, my: 1, a: 1, to: 1, how: 1, turn: 1, make: 1, edit: 1, enable: 1, disable: 1, toggle: 1 }
// without the filler words
function plain(q) { var words = q.split(" ").filter(function (w) { return !FILLER[w] }); return words.length ? words.join(" ") : q }
function normalise(q) {
    q = plain(String(q || "").slice(0, 256).trim().toLowerCase().replace(/\s+/g, " "))
    if (PHRASES[q]) return PHRASES[q]
    return q.split(" ").map(function (w) { return WORDS[w] || w }).join(" ")
}

function score(q, s) {
    if (!s) return -1
    s = String(s).toLowerCase()
    if (s === q) return 1200
    if (s.indexOf(q) === 0) return 900 - Math.min(90, s.length - q.length)
    var idx = s.indexOf(q)
    // "lock" inside "Screen & lock" is a word; inside "Clock" it is noise and ranks under every real word hit
    if (idx > 0 && /[^a-z0-9]/.test(s[idx - 1])) return 700 - Math.min(60, idx)
    if (idx > 0) return 300 - Math.min(60, idx)
    if (q.length < 5) return -1                     // short words fit into anything: "wifi" is in "WIndow that FIlls"
    var qi = 0, last = -2, sc = 0
    for (var i = 0; i < s.length && qi < q.length; i++) {
        if (s[i] === q[qi]) {
            if (i === last + 1) sc += 12
            else if (i === 0 || /[\s\-_.·]/.test(s[i - 1])) sc += 9
            else sc += 2
            last = i; qi++
        }
    }
    // a subsequence spread over the label ("font" in "Retry failed translations") is not a match
    if (qi < q.length || sc < q.length * 8) return -1
    return 150 + sc - Math.min(80, s.length)
}

// one entry against one query; search() tries the typed words and their normalised form and keeps the better
function entryScore(q, e) {
    var terms = q.split(" ")
    var best = score(q, e.label)
    if (terms.length > 1) {
        var haystack = [e.label, e.card, e.keywords, groupOf(e)].join(" ").toLowerCase()
        if (terms.every(t => haystack.indexOf(t) >= 0)) best = Math.max(best, 500 + terms.filter(t => String(e.label).toLowerCase().indexOf(t) >= 0).length * 60)
    }
    // card names and keywords only count as substrings: fuzzy subsequence there is pure noise.
    // Compare the discounted value: assigning it when it is lower than an already good label score sunk the row.
    if (e.card && String(e.card).toLowerCase().indexOf(q) >= 0) {
        var byCard = score(q, e.card) * 0.8
        if (byCard > best) best = byCard
    }
    if (e.keywords && String(e.keywords).toLowerCase().indexOf(q) >= 0) {
        var byKeys = score(q, e.keywords) * 0.7
        if (byKeys > best) best = byKeys
    }
    // a section or tab name ("music", "privacy", "theme") leads to the cards of that place, ahead of a same-named option
    if (e.kind === "card") {
        var sec = score(q, Nav.sectionTitle(Nav.normTab(e.tab), e.section))
        var bySection = Math.max(sec >= 1200 ? sec + 5 : sec * 0.95, score(q, tabName(e.tab)) * 0.9)
        if (bySection > 0 && String(e.label).toLowerCase().indexOf(q) >= 0) bySection += 10   // "dock": App dock before its neighbours
        if (bySection > best) best = bySection
    }
    return best
}

function search(q) {
    var typed = String(q || "").slice(0, 256).trim().toLowerCase().replace(/\s+/g, " ")
    var norm = normalise(q)
    if (!norm) return []
    var out = [], taken = []
    // the names people use come first; the setting behind one is not listed a second time
    Common.LIST.concat(Common.DOORS).forEach(function (c, order) {
        var fits = Math.max(Common.fit(norm, c), Common.fit(typed, c), Common.fit(plain(typed), c))
        var hit = fits <= 0 ? null : c.act ? doorEntry(c) : commonEntry(c)
        if (!hit) return
        out.push({ entry: hit, score: fits + (c.act === "wallpaper" ? 1 : 0), at: order - 1000 })
        if (hit.item !== hit.cardItem) taken.push(hit.item)
    })
    for (var i = 0; i < entries.length; i++) {
        var e = entries[i]
        if (!e.item || taken.indexOf(e.item) >= 0 || e.kind === "module" && rowOf(e.label)) continue
        var best = entryScore(norm, e)
        if (typed && typed !== norm) best = Math.max(best, entryScore(typed, e))
        if (e.kind === "module") best *= 0.75               // one module's option, after a page of its own
        if (best > 0) out.push({ entry: e, score: best, at: i })
    }
    // ties: the page named after the words typed, the setting's own page before HOME's shortcut, then registration order (the engine's sort is not stable, so equal
    // scores used to change places whenever a card was added somewhere)
    var shortcut = function (o) { return Nav.normTab(o.entry.tab) === "home" ? 1 : 0 }
    var named = function (o) { var g = groupOf(o.entry).toLowerCase(); return norm.split(" ").filter(function (w) { return g.indexOf(w) >= 0 }).length }
    out.sort(function (a, b) { return b.score - a.score || shortcut(a) - shortcut(b) || named(b) - named(a) || a.at - b.at })
    var seen = Object.create(null), res = []
    for (var j = 0; j < out.length && res.length < 8; j++) {
        var e = out[j].entry
        var k = JSON.stringify([e.kind, e.tab, e.section, e.card, e.label])
        if (seen[k]) continue
        seen[k] = true
        res.push(e)
    }
    return res
}
