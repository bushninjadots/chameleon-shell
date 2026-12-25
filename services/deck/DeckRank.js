.pragma library
// DeckRank — pure ranking for the Command Deck (no QML, no I/O; node-tested by tools/deck-check.mjs).
//   rank(items, query, tab, usage, nowSec) → [{ item, sect }] in display order
//   fill(run, values) → command with <placeholders> replaced by the typed values
// Empty query: the active tab only, PINNED first, then up to 5 most-used (FRECENT), then each group in scan order, then
// what is not installed (MISSING). Items marked "aside" (the shell's own scripts) are left out until a query finds them.
// With a query: every tab, best match first, pins and frecency as tie-breakers; sect is the item's group. Groups with
// only aside items follow the others, and MISSING is always last: the first row is one that can run.

var TABS = ["KEYS", "TOOLS", "COMMANDS"]

// one token against one field: 0 = no match; higher is better (word start > substring > in-order letters)
function tokenScore(tok, field) {
    if (!field) return 0
    var f = field.toLowerCase(), at = f.indexOf(tok)
    if (at >= 0 && f.split(/[\s\/._:+-]+/).indexOf(tok) >= 0) return 120
    if (at === 0) return 100
    if (at > 0) return /[\s\/._:+-]/.test(f.charAt(at - 1)) ? 80 : 60 - Math.min(at, 20)
    if (tok.length < 3) return 0
    // in-order letters, but only within a tight span (gst → "git status", not letters strewn across a sentence)
    var j = 0, start = -1
    for (var i = 0; i < f.length && j < tok.length; i++) if (f.charAt(i) === tok.charAt(j)) { if (j === 0) start = i; j++ }
    return j === tok.length && i - start <= tok.length * 4 ? 25 : 0
}

// fields and their weights; keys rows also match their key combos ("super shift")
function fieldsOf(it) {
    // every IPC row starts with the same long "qs ipc -p … call": only what follows tells them apart
    var run = it.kind === "ipc" ? String(it.run || "").replace(/^.* call /, "") : it.run
    return [[it.name, 3], [run, 2], [(it.keys || []).join(" "), 2], [it.blurb, 1], [it.group, 1], [it.words, 1]]
}

function score(it, tokens) {
    var total = 0, fs = fieldsOf(it)
    for (var t = 0; t < tokens.length; t++) {
        var best = 0
        for (var k = 0; k < fs.length; k++) best = Math.max(best, tokenScore(tokens[t], fs[k][0]) * fs[k][1])
        if (best === 0) return -1
        total += best
    }
    return total
}

function frecency(use, nowSec) {
    if (!use) return 0
    var days = Math.max(0, (nowSec - (use[1] || 0)) / 86400)
    return (use[0] || 0) * Math.pow(0.5, days / 7)
}

function tokensOf(q) {
    return String(q || "").toLowerCase().split(/\s+/).filter(function (w) { return w.length > 0 })
}

function rank(items, query, tab, usage, nowSec) {
    usage = usage || {}
    var pins = usage.pins || [], use = usage.use || {}, tokens = tokensOf(query), out = []
    var isPin = function (it) { return pins.indexOf(it.id) >= 0 }
    if (tokens.length) {
        var hits = []
        for (var i = 0; i < items.length; i++) {
            var s = score(items[i], tokens)
            if (s > 0) hits.push({ it: items[i], s: s + (isPin(items[i]) ? 40 : 0) + Math.min(30, frecency(use[items[i].id], nowSec) * 5), o: i })
        }
        var tier = function (it) { return it.installed === false ? 2 : it.aside && !isPin(it) ? 1 : 0 }
        hits.sort(function (a, b) { return tier(a.it) - tier(b.it) || b.s - a.s || a.o - b.o })
        // keep each group together, groups ordered by their best hit
        var order = [], members = {}
        for (var h = 0; h < hits.length; h++) {
            var g = hits[h].it.installed === false ? "MISSING" : hits[h].it.group
            if (!members[g]) { members[g] = []; order.push(g) }
            members[g].push(hits[h].it)
        }
        order.forEach(function (g) { members[g].forEach(function (it) { out.push({ item: it, sect: g }) }) })
        return out
    }
    var pool = items.filter(function (it) { return it.tab === tab && (!it.aside || isPin(it) || frecency(use[it.id], nowSec) > 0.05) })
    var taken = {}
    pool.filter(isPin).forEach(function (it) { out.push({ item: it, sect: "PINNED" }); taken[it.id] = true })
    pool.filter(function (it) { return !taken[it.id] && it.installed !== false && frecency(use[it.id], nowSec) > 0.05 })
        .sort(function (a, b) { return frecency(use[b.id], nowSec) - frecency(use[a.id], nowSec) })
        .slice(0, 5)
        .forEach(function (it) { out.push({ item: it, sect: "FRECENT" }); taken[it.id] = true })
    var groups = [], byGroup = {}, missing = []
    pool.forEach(function (it) {
        if (taken[it.id]) return
        if (it.installed === false) { missing.push({ item: it, sect: "MISSING" }); return }
        if (!byGroup[it.group]) { byGroup[it.group] = []; groups.push(it.group) }
        byGroup[it.group].push(it)
    })
    groups.forEach(function (g) { byGroup[g].forEach(function (it) { out.push({ item: it, sect: g }) }) })
    return out.concat(missing)
}

// how many of a tab's items stay out of the list until a search finds them
function asideCount(items, tab) { return items.filter(function (it) { return it.tab === tab && it.aside }).length }

// a section's heading in plain words; searching mixes the tabs, so a keybind group then says it is one
function sectLabel(sect, searching) {
    if (sect === "FRECENT") return "OFTEN USED"
    if (sect === "MISSING") return "NOT INSTALLED"
    return String(sect).replace(/^KEYS \/\/ /, searching ? "KEYS · " : "").toUpperCase()
}

// the word at the end of a row: what Enter leads to. Keys show their caps instead, Chameleon's own panels just open.
function tag(item) {
    if (item.kind === "key" || item.installed === false) return ""
    if ((item.placeholders || []).length) return "FILL IN"
    return item.kind === "ipc" ? "" : item.tui ? "WINDOW" : "TERMINAL"
}

// index of the first row of every section: the ruler's group anchors
function anchors(rows) {
    var out = [], last = null
    for (var i = 0; i < rows.length; i++) if (rows[i].sect !== last) { out.push({ index: i, sect: rows[i].sect }); last = rows[i].sect }
    return out
}

function placeholderValue(values, name) {
    if (!values || !Object.prototype.hasOwnProperty.call(values, name)) return ""
    return String(values[name])
}

function fill(run, values) {
    return String(run || "").replace(/<([a-z0-9_-]+)>/g, function (match, name) {
        var value = placeholderValue(values, name)
        if (!value.trim()) return match
        return "'" + value.replace(/['\\]/g, function (character) { return "\\" + character }) + "'"
    })
}

function invocation(run, values) {
    var args = [], missing = []
    var command = String(run || "").replace(/<([a-z0-9_-]+)>/g, function (match, name) {
        var value = placeholderValue(values, name)
        if (!value.trim()) { missing.push(name); return match }
        args.push(value)
        return "$argv[" + args.length + "]"
    })
    return { command: command, args: args, missing: missing }
}

function runMode(item, background) {
    return item.kind === "ipc" ? "quiet" : item.tui ? "tui" : background ? "bg" : "term"
}

// usage after one run: count + 1, last = now
function bump(usage, id, nowSec) {
    var u = { pins: (usage && usage.pins || []).slice(), use: Object.assign({}, usage && usage.use || {}) }
    var cur = u.use[id] || [0, 0]
    u.use[id] = [cur[0] + 1, nowSec]
    return u
}

function togglePin(usage, id) {
    var u = { pins: (usage && usage.pins || []).slice(), use: Object.assign({}, usage && usage.use || {}) }
    var at = u.pins.indexOf(id)
    if (at >= 0) u.pins.splice(at, 1); else u.pins.unshift(id)
    return u
}
