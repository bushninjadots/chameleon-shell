.pragma library
// DeckRank — pure ranking for the Command Deck (no QML, no I/O; node-tested by tools/deck-check.mjs).
//   rank(items, query, tab, usage, nowSec) → [{ item, sect }] in display order
//   fill(run, values) → command with <placeholders> replaced by the typed values
// Empty query: the active tab only, the shortcuts of the program in front, then PINNED, then up to 5 most-used (FRECENT), then each group in scan order, then
// what is not installed (MISSING). Items marked "aside" (the shell's own scripts) are left out until a query finds them.
// With a query: every tab, best match first, pins and frecency as tie-breakers; sect is the item's group. Groups with
// only aside items follow the others, and MISSING is always last: the first row is one that can run.

var TABS = ["KEYS", "TOOLS", "COMMANDS", "HISTORY"]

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
        var hits = [], ids = {}
        items.forEach(function (it) { ids[it.id] = true })
        for (var i = 0; i < items.length; i++) {
            if ((items[i].tab === "HISTORY") !== (tab === "HISTORY")) continue      // History is searched on its own
            if (items[i].own && ids[items[i].own]) continue                          // the row itself shows its keys
            var s = score(items[i], tokens)
            if (s > 0) hits.push({ it: items[i], s: s + (isPin(items[i]) ? 40 : 0) + (items[i].front ? 20 : 0) + Math.min(30, frecency(use[items[i].id], nowSec) * 5), o: i })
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
    // the program in front comes before everything (deck-scan.py app_keys)
    pool.filter(function (it) { return it.front }).forEach(function (it) { out.push({ item: it, sect: it.group }); taken[it.id] = true })
    pool.filter(function (it) { return !taken[it.id] && isPin(it) }).forEach(function (it) { out.push({ item: it, sect: "PINNED" }); taken[it.id] = true })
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
    if (item.source === "run") return item.code === 0 ? "✓" : item.code === 130 || item.code === 143 ? "STOPPED" : "[!] FAILED"
    if (item.kind === "key" || item.kind === "make" || item.installed === false) return ""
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

// ── a new shortcut, pressed in the deck (modules/deck/DeckRebind.qml) ──
// Qt's key, modifiers and scan code as Hyprland writes it: { raw: "65:slash", label: "SUPER+SHIFT+/" }; null while only
// modifiers are down, { error } when it can't be one
var MODKEYS = [[0x10000000, 64, "SUPER"], [0x04000000, 4, "CTRL"], [0x08000000, 8, "ALT"], [0x02000000, 1, "SHIFT"]]
var NAMED = {
    0x01000001: ["tab", "TAB"], 0x01000002: ["tab", "TAB"], 0x01000003: ["backspace", "BACKSPACE"], 0x01000004: ["return", "ENTER"], 0x01000005: ["kp_enter", "KP_ENTER"],
    0x01000000: ["escape", "ESCAPE"], 0x01000006: ["insert", "INSERT"], 0x01000007: ["delete", "DELETE"], 0x01000008: ["pause", "PAUSE"], 0x01000009: ["print", "PRINT"],
    0x01000010: ["home", "HOME"], 0x01000011: ["end", "END"], 0x01000012: ["left", "LEFT"], 0x01000013: ["up", "UP"], 0x01000014: ["right", "RIGHT"],
    0x01000015: ["down", "DOWN"], 0x01000016: ["prior", "PRIOR"], 0x01000017: ["next", "NEXT"], 0x20: ["space", "SPACE"], 0x2f: ["slash", "/"], 0x2c: ["comma", ","], 0x2e: ["period", "."],
    0x2d: ["minus", "-"], 0x3d: ["equal", "="], 0x3b: ["semicolon", ";"], 0x27: ["apostrophe", "'"], 0x5b: ["bracketleft", "["], 0x5d: ["bracketright", "]"],
    0x5c: ["backslash", "\\"], 0x60: ["grave", "`"], 0x3c: ["less", "<"]
}
var PLACES = { 20: "-", 21: "=", 34: "[", 35: "]", 47: ";", 48: "'", 49: "`", 51: "\\", 59: ",", 60: ".", 61: "/", 94: "<" }
function pressed(key, mods, scan) {
    if (key >= 0x01000020 && key <= 0x01000026 || key === 0x01001103 || key === 0 || key === 0x01ffffff) return null
    var mask = 0, words = []
    MODKEYS.forEach(function (m) { if (mods & m[0]) { mask += m[1]; words.push(m[2]) } })
    var name = null, shift = (mask & 1) !== 0
    if (key >= 0x41 && key <= 0x5a) name = [String.fromCharCode(key).toLowerCase(), String.fromCharCode(key)]
    else if (key >= 0x01000030 && key <= 0x01000047) name = ["f" + (key - 0x0100002f), "F" + (key - 0x0100002f)]
    else if (key >= 0x30 && key <= 0x39 && !(mods & 0x20000000)) name = [String.fromCharCode(key), String.fromCharCode(key)]
    else if (shift && scan >= 10 && scan <= 19) name = [String((scan - 9) % 10), String((scan - 9) % 10)]
    // with Shift a sign key says another sign ("?"): Hyprland wants the key itself, so its place on the board
    else if (shift && PLACES[scan] && !(NAMED[key] && key >= 0x01000000)) name = ["code:" + scan, PLACES[scan]]
    else if (NAMED[key]) name = NAMED[key]
    if (!name && scan > 8 && scan < 256) name = ["code:" + scan, "KEY " + scan]
    if (!name) return { error: "key" }
    if (!(mask & 76) && !/^f\d/.test(name[0]) && name[0] !== "print" && name[0] !== "pause") return { error: "modifier" }
    return { raw: mask + ":" + name[0], label: words.concat([name[1]]).join("+") }
}

// who has these keys now: { item, raw } or null. By name too, because one key can be written in two ways (slash, code:61)
function holder(items, combo) {
    for (var i = 0; i < items.length; i++) {
        var it = items[i]
        if (it.kind !== "key" || it.source === "app") continue
        var at = (it.combos || []).indexOf(combo.raw)
        if (at < 0) at = (it.keys || []).indexOf(combo.label)
        if (at >= 0) return { item: it, raw: it.combos[at] }
    }
    return null
}

// ── your own chains: several commands under one name (services/DeckChains.qml) ──
function quote(word) { return "'" + String(word).replace(/['\\]/g, function (c) { return "\\" + c }) + "'" }

function chainItem(chain, toolDir, when) {      // when: "every day at 08:30" (DeckAuto.says), or nothing
    var n = chain.steps.length
    return { id: "chain." + chain.id, kind: "cmd", tab: "COMMANDS", group: "Your chains", name: chain.name, source: "chain", chain: chain.id,
        blurb: (when ? when + " · " : "") + n + (n === 1 ? " step: " : " steps: ") + chain.steps.map(function (s) { return s.name }).join(", "), run: quote(toolDir + "/deck-chain.py") + " " + chain.id,
        tui: false, installed: true, placeholders: [], bin: "~", words: "chain macro sequence",
        anatomy: chain.steps.map(function (s, i) { return [(i + 1) + ". " + s.name, s.run === s.name ? "" : s.run] }) }
}

// the step a row becomes, or { error }
function stepOf(item, values, toolDir) {
    if (!item || item.kind === "make") return { error: "none" }
    if (item.chain) return { error: "chain" }
    if (item.argv) return { name: item.name, run: fillArgs(item.argv[5], item.argv.slice(6)) }      // keys given in the deck
    if (item.kind === "key") return item.runnable && item.desc ? { name: item.name, run: quote(toolDir + "/deck-bind.sh") + " " + quote(item.desc) } : { error: "key" }
    if (item.installed === false) return { error: "missing" }
    var run = fill(item.run, values)
    if (invocation(item.run, values).missing.length) return { error: "fields" }
    return { name: item.kind === "ipc" || !(item.placeholders || []).length ? item.name : run, run: run }
}

function slugOf(name, used) {
    var base = String(name).toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 32) || "chain", id = base, n = 2
    while (used.indexOf(id) >= 0) id = base + "-" + n++
    return id
}

// ── what you ran (services/DeckRuns.qml) ──
function took(seconds) { return seconds < 1 ? "" : seconds < 60 ? Math.round(seconds) + " s" : seconds < 3600 ? Math.round(seconds / 60) + " min" : (seconds / 3600).toFixed(1) + " h" }

function two(n) { return (n < 10 ? "0" : "") + n }
function runItem(run, nowMs) {
    var at = new Date(run.at * 1000), today = new Date(nowMs), day = function (d) { return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime() }
    var days = Math.round((day(today) - day(at)) / 86400000)
    var line = fillArgs(run.command, run.args || []), chain = /^chain\./.test(run.id)      // a chain's command is only its number here
    return { id: "run." + run.at + "." + run.id, kind: "cmd", tab: "HISTORY", source: "run", group: days <= 0 ? "Today" : days === 1 ? "Yesterday" : "Earlier", name: run.name,
        blurb: [two(at.getHours()) + ":" + two(at.getMinutes()), took(run.took)].filter(Boolean).join(" · ") + (run.name === line || chain ? "" : "   " + line),
        run: line, said: chain ? "" : line, rerun: { id: run.id, command: run.command, args: run.args || [], mode: run.mode }, code: run.code, out: run.out || [],
        tui: run.mode === "tui", installed: true, placeholders: [], bin: "~", words: "", anatomy: [] }
}
function fillArgs(command, args) { return String(command).replace(/\$argv\[(\d+)\]/g, function (all, n) { return args[n - 1] === undefined ? all : quote(args[n - 1]) }) }

// ── pictures and tips ──
// the line icon for a row without a program icon: by what it is called, then by its group
var GLYPHS = [[/terminal|shell|console/i, "lines"], [/browser|web/i, "cloud"], [/launcher|apps?\b/i, "apps"], [/screenshot|capture/i, "camera"], [/record/i, "record"], [/lens/i, "lens"],
    [/wi-?fi|network/i, "wifi"], [/bluetooth/i, "bt"], [/volume|sound|audio|mixer|loud/i, "vol"], [/mute/i, "volMute"], [/music|song|player|inkwell/i, "wave"], [/bright/i, "sun"], [/notif|disturb/i, "bell"],
    [/note/i, "note"], [/stash/i, "stash"], [/clipboard|copy|paste/i, "list"], [/lock/i, "lock"], [/log ?out/i, "logout"], [/power|shut|restart|sleep/i, "power"], [/setting|config/i, "gear"],
    [/wallpaper|colou?r|look|theme/i, "eyedropper"], [/game/i, "gamepad"], [/radio/i, "radio"], [/calendar|clock|time/i, "clock"], [/keyboard|keys?\b|deck/i, "keyboard"],
    [/update|upgrade|install|download/i, "download"], [/clos|kill|quit/i, "close"], [/workspace|overview/i, "bento"], [/window|split|float|focus|full/i, "panels"], [/search|find/i, "lens"], [/file|folder/i, "tray"]]
var GROUPS = [[/^your chains/i, "list"], [/git/i, "stash"], [/package|update/i, "download"], [/looks|skins|wallpaper/i, "eyedropper"], [/system/i, "cpu"], [/screen|hyprland/i, "monitor"], [/setups|window/i, "panels"],
    [/media/i, "vol"], [/chameleon/i, "gear"], [/keys|^in /i, "keyboard"]]
function glyph(item) {
    if (item.kind === "make") return "plus"
    if (item.source === "run") return item.code === 0 ? "check" : "close"
    var hit = null, seek = function (table, text) { for (var i = 0; !hit && i < table.length; i++) if (table[i][0].test(text)) hit = table[i][1] }
    if (item.source !== "chain" && item.source !== "app") seek(GLYPHS, item.name)
    seek(GROUPS, item.group)
    return hit || "lines"
}

// a run that takes a picture of the screen or reads from it: the deck must be gone at once
function seesScreen(item) { return /grim|slurp|screenshot|hyprshot|hyprpicker|recorder|capture|lens/i.test([item.name, item.run, item.blurb].join(" ")) }

// can this row be given keys?
function giveable(item) {
    return !!item && item.kind !== "make" && item.source !== "app" && item.source !== "run" && item.installed !== false && (item.kind !== "key" || (item.combos || []).length > 0)
}

// the keys that would have done the same, when a row was run from here often enough to mention it: the 3rd, 10th, 30th… time
function tip(items, item, count) {
    if (count !== 3 && count !== 10 && count % 30 !== 0 || !count || item.source === "app" || item.source === "run") return ""
    var same = item.kind === "key" ? item : items.find(function (k) {
        return k.kind === "key" && (k.own === item.id || item.kind === "ipc" && k.source !== "app" && k.name.toLowerCase() === item.name.toLowerCase()) })
    return same && same.keys && same.keys.length ? same.keys[0].split("+").join(" + ") : ""
}
