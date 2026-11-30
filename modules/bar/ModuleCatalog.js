.pragma library
// ModuleCatalog — one list of bar module keys + display names, and the pure layout edits that move a module
// between bar sections (left/center/right) and notch bays. Callers pass a CLONED layout (ShellState.clone)
// and assign the result back; nothing here touches ShellState.

var names = {
    workspaces: "WORKSPACES", clock: "CLOCK", net: "NET", volume: "VOLUME", sysstatus: "SYS.STATUS",
    cpumem: "CPU / MEM", settings: "SETTINGS", cpumeter: "CPU METER", memmeter: "MEM METER",
    audiometer: "AUDIO METER", barcode: "BARCODE", visualizer: "VISUALISER", notifications: "NOTIFICATIONS",
    tray: "SYSTEM TRAY", layout: "HYPR LAYOUT", herdr: "HERDR AGENTS", updates: "UPDATES", shot: "SCREENSHOT", record: "RECORD", bento: "BENTO", expander: "EXPANDER"
}
var sections = ["left", "center", "right"]

function keys() { return Object.keys(names).filter(function (k) { return k !== "expander" }) }
function label(k) { return names[k] || String(k).toUpperCase() }

// Where a module currently lives on one bar: { section: "right" } | { bay: 1 } | null
function locate(bar, key) {
    for (var i = 0; i < sections.length; i++)
        if ((bar[sections[i]] || []).indexOf(key) >= 0) return { section: sections[i] }
    var bays = bar.notches || []
    for (var b = 0; b < bays.length; b++)
        if ((bays[b].modules || []).indexOf(key) >= 0) return { bay: b }
    return null
}

function _renameOverride(L, from, to) {
    if (from === to || !L.moduleOverrides || !L.moduleOverrides[from]) return
    L.moduleOverrides[to] = L.moduleOverrides[from]
    delete L.moduleOverrides[from]
}
function _detach(L, barId, key) {
    var bar = L.bars[barId], at = locate(bar, key)
    if (!at) return ""
    if (at.section) { bar[at.section] = bar[at.section].filter(function (k) { return k !== key }); return at.section }
    bar.notches[at.bay].modules = bar.notches[at.bay].modules.filter(function (k) { return k !== key })
    return "notch" + at.bay
}

// Move `key` into bay `bayIndex` (from a section or another bay). Per-module overrides follow it.
function placeInBay(L, barId, key, bayIndex) {
    var bar = L.bars[barId], bays = bar.notches || []
    if (!bays[bayIndex]) return L
    var from = _detach(L, barId, key)
    var mods = (bays[bayIndex].modules || []).slice()
    if (mods.indexOf(key) < 0) mods.push(key)
    bays[bayIndex].modules = mods
    if (from) _renameOverride(L, barId + "." + from + "." + key, barId + "." + "notch" + bayIndex + "." + key)
    return L
}

// Take `key` out of its bay; back to a bar section when `toSection` is given, otherwise stashed.
function removeFromBay(L, barId, key, toSection) {
    var from = _detach(L, barId, key)
    if (toSection) {
        var bar = L.bars[barId], arr = (bar[toSection] || []).slice()
        if (arr.indexOf(key) < 0) arr.push(key)
        bar[toSection] = arr
        if (from) _renameOverride(L, barId + "." + from + "." + key, barId + "." + toSection + "." + key)
    }
    return L
}
