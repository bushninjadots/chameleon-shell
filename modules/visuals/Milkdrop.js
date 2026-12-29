.pragma library

// Milkdrop — pure helpers for the real MilkDrop presets (Milkdrop.qml): the list, searching it, what comes next, and the
// file that keeps your favourites. Checked by tools/visuals-check.mjs.

// "Dancer/Glowsticks/Tripgnosis - Glowsticks (Blacklight Remix).milk" → { path, name, folder, find }. The pack's own
// transitions end in black: they are no pictures to stay with.
function parse(text) {
    var out = []
    String(text || "").split("\n").forEach(function (path) {
        if (!/\.milk$/.test(path) || path[0] === "!" || path[0] === "/" || /(^|\/)\.\.(\/|$)/.test(path)) return
        var parts = path.split("/"), name = parts[parts.length - 1].replace(/\.milk$/, "").replace(/\s+/g, " ").trim()
        if (name.length < 6 && parts.length > 1) name = parts[parts.length - 2] + " " + name       // "01"
        out.push({ path: path, name: name, folder: parts.length > 1 ? parts[0] : "", find: (parts.slice(0, -1).join(" ") + " " + name).toLowerCase() })
    })
    return out
}
// the shell's own presets (tools/milkdrop/presets), which show the cover of the song that plays; they lead the list
var COVER = "Song cover"
var OWN = ["Melting cover", "Cover tunnel", "Cover kaleidoscope"].map(function (n) { return { path: COVER + "/" + n + ".milk", name: n, folder: COVER, find: (COVER + " " + n + " chameleon album art").toLowerCase() } })
function isOwn(path) { return OWN.some(function (p) { return p.path === path }) }
function folders(all) {
    var seen = {}
    all.forEach(function (p) { if (p.folder) seen[p.folder] = true })
    return Object.keys(seen).sort(function (a, b) { return a === COVER ? -1 : b === COVER ? 1 : a < b ? -1 : 1 })
}
// only: "" everything, "*" the favourites, or a folder
function pool(all, only, favourites) {
    return !only ? all : all.filter(function (p) { return only === "*" ? favourites[p.path] === true : p.folder === only })
}
// every word, in any order
function search(list, words) {
    var w = String(words || "").toLowerCase().split(/\s+/).filter(Boolean)
    return !w.length ? list : list.filter(function (p) { return w.every(function (x) { return p.find.indexOf(x) >= 0 }) })
}
// the preset after `path`: any that was not on lately, or the next in the list. dice: 0..1
function following(list, path, shuffled, lately, bad, dice) {
    var good = list.filter(function (p) { return !bad[p.path] })
    if (!good.length) return ""
    if (!shuffled) return good[(good.findIndex(function (p) { return p.path === path }) + 1) % good.length].path
    var recent = {}
    lately.slice(-Math.min(200, Math.floor(good.length / 2))).concat([path]).forEach(function (p) { recent[p] = true })
    var fresh = good.filter(function (p) { return !recent[p.path] })
    if (!fresh.length) fresh = good
    return fresh[Math.min(fresh.length - 1, Math.floor(dice * fresh.length))].path
}

// three colours for the program: "0.1 0.2 …", red, green and blue of each
function inks(colours) { return colours.map(function (c) { return [c.r, c.g, c.b].map(function (v) { return v.toFixed(3) }).join(" ") }).join(" ") }

// the pointer, for the program: "hand x y down"
function hand(p) { return "hand " + Math.round(p.x) + " " + Math.round(p.y) + " " + (p.down ? 1 : 0) }

// ── the file ── { version, favourites: [path], last, only, shuffle, bad: [path] }
function read(text) {
    var o = null
    try { o = JSON.parse(text) } catch (e) { return null }
    if (!o || typeof o !== "object" || Array.isArray(o)) return null
    function set(list) { var s = {}; (Array.isArray(list) ? list : []).forEach(function (p) { if (typeof p === "string") s[p] = true }); return s }
    return { favourites: set(o.favourites), bad: set(o.bad), last: typeof o.last === "string" ? o.last : "", only: typeof o.only === "string" ? o.only : "", shuffle: o.shuffle !== false }
}
function write(s) {
    return JSON.stringify({ version: 1, favourites: Object.keys(s.favourites), bad: Object.keys(s.bad), last: s.last, only: s.only, shuffle: s.shuffle }) + "\n"
}
