.pragma library
.import "StateValidator.js" as V

// StateRepair — loading older or damaged settings without losing the rest of the file. Used for state/*.json at load
// (StateParser), snapshots and imported setups (SetupTransfer) and presets (ShellState.applyPresetData).

// Retired enum values and what replaced them. Saved files, snapshots, setups and presets may still hold them; new writes may not.
var retired = { border: { brackets: "hairline", clamps: "hairline" } }   // corner brackets were removed 2026-12-03
// Replaces retired values in place; true when something changed.
function migrateRetired(file, doc) {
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
