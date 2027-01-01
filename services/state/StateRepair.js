.pragma library
.import "StateValidator.js" as V

// StateRepair — loading older or damaged settings without losing the rest of the file. Used for state/*.json at load
// (StateParser), snapshots and imported setups (SetupTransfer) and presets (ShellState.applyPresetData).

// Retired enum values and what replaced them. Saved files, snapshots, setups and presets may still hold them; new writes may not.
var retired = { border: { brackets: "hairline", clamps: "hairline" } }   // corner brackets were removed 2026-12-03
// Replaces retired values in place; true when something changed.
function migrateRetired(file, doc) {
    if (file === "hud") return dropWidgets(doc)
    // from before hypr.owned: everything in it was written to Hyprland, and stays so
    if (file === "hypr") { if (!doc || doc.owned !== undefined) return false; doc.owned = ["*"]; return true }
    if (file !== "layout" && file !== "geometry") return false
    var changed = false
    function walk(o, depth) {
        if (o === null || typeof o !== "object" || depth > 16) return
        for (var k of Object.keys(o)) {
            var map = Object.prototype.hasOwnProperty.call(retired, k) ? retired[k] : null
            if (map && typeof o[k] === "string" && Object.prototype.hasOwnProperty.call(map, o[k])) { o[k] = map[o[k]]; changed = true }
            else walk(o[k], depth + 1)
        }
    }
    walk(doc, 0)
    if (file === "layout") for (var gone of ["radio", "news"]) if (doc[gone] !== undefined) { delete doc[gone]; changed = true }
    if (file === "layout" && slimBar(doc)) changed = true
    return (file === "layout" && dropModules(doc, 0)) || changed
}
// For a few hours on 2026-12-31 the looks came with taller bars and a large clock. A setup that still has exactly those sizes gets
// the slim ones: [clock, bar height, its notch depths], before and after. Without its large clock a bar is somebody's own choice.
var GREW = {
    "classic-island": ["top.notch0.clock", 42, [30], 34, [16]], "cutout-prism": ["top.notch0.clock", 38, [36], 30, [20]],
    "glass-pills": ["top.notch1.clock", 12, [38, 56, 38], 12, [32, 38, 32]], "notch": ["top.notch0.clock", 1, [60], 1, [42]],
    "prism-wings": ["top.center.clock", 46, [], 40, []], "rounded-islands": ["top.notch0.clock", 12, [44], 12, [32]],
    "straight": ["top.center.clock", 44, [], 34, []]
}
function slimBar(doc) {
    var g = doc && Object.prototype.hasOwnProperty.call(GREW, doc.look) ? GREW[doc.look] : null
    var bar = g && doc.bars && doc.bars.top, clock = g && doc.moduleOverrides && doc.moduleOverrides[g[0]]
    if (!bar || !clock || clock.clockStyle !== "large" || bar.height !== g[1]) return false
    var bays = Array.isArray(bar.notches) ? bar.notches : []
    if (bays.length !== g[2].length || bays.some(function (n, i) { return !n || n.depth !== g[2][i] })) return false
    bar.height = g[3]
    bays.forEach(function (n, i) { n.slope = Math.round((Number(n.slope) || 0) * g[4][i] / n.depth); n.depth = g[4][i] })
    delete clock.clockStyle
    if (!Object.keys(clock).length) delete doc.moduleOverrides[g[0]]
    return true
}
// The pirate radio, the spoken news and the Front page widget were removed 2026-12-30: older settings, skins and setups lose their
// button, their settings and the widget, and keep the rest.
function dropModules(o, depth) {
    if (o === null || typeof o !== "object" || depth > 16) return false
    var changed = false
    for (var k of Object.keys(o)) {
        if (k === "pinnedApps") continue
        if (Array.isArray(o[k]) && o[k].indexOf("radio") >= 0) { o[k] = o[k].filter(function (m) { return m !== "radio" }); changed = true }
        else if (dropModules(o[k], depth + 1)) changed = true
    }
    return changed
}
function dropWidgets(doc) {
    var changed = false
    for (var at of ["desktopWidgets", "codingWidgets"]) {
        var all = doc && doc[at]
        if (!all || typeof all !== "object" || Array.isArray(all)) continue
        for (var out of Object.keys(all)) {
            if (!Array.isArray(all[out])) continue
            var kept = all[out].filter(function (w) { return !w || w.type !== "paper" })
            if (kept.length !== all[out].length) { all[out] = kept; changed = true }
        }
    }
    return changed
}
// Removes only the values that fail checkDocument, so each falls back to its default and the rest of the file is kept.
// Mutates doc; returns the removed paths. A list is kept or removed whole, except for bad keys of objects inside it.
function repairDocument(file, doc, defaults) {
    function bad(k, v, def, path, depth) { return V._structure(file, v, def, path, depth) || V._walk(file, k, v, path, depth - 1) }
    function repair(o, def, path, depth) {
        var out = []
        for (var k of Object.keys(o)) {
            var p = path ? path + "." + k : k
            if (k === "__proto__" || k === "constructor" || k === "prototype") { delete o[k]; out.push(p); continue }
            var d = def && typeof def === "object" && Object.prototype.hasOwnProperty.call(def, k) ? def[k] : undefined
            if (!bad(k, o[k], d, p, depth)) continue
            var inner = o[k] !== null && typeof o[k] === "object" && depth < 16 ? repair(o[k], d, p, depth + 1) : []
            if (inner.length && !bad(k, o[k], d, p, depth)) { out = out.concat(inner); continue }
            if (Array.isArray(o)) continue   // the list itself still fails: its owner removes it
            delete o[k]; out.push(p)
        }
        return out
    }
    return repair(doc, defaults, "", 1)
}
