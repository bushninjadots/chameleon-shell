.pragma library
.import "StateHelpers.js" as H

// LayoutEdits — in-place edits on a CLONED layout for ShellState's module/expander/notch API. Each returns false when
// nothing changed (ShellState then skips the assignment and the save); addExpander returns the new key's info or null.

function isExpanderKey(key) { return key === "expander" || (typeof key === "string" && key.indexOf("expander_") === 0) }

function patchModule(L, moduleKey, patch) {
    const mo = L.moduleOverrides || (L.moduleOverrides = {})
    const o = mo[moduleKey] || (mo[moduleKey] = {})
    for (const k in patch) {
        if (patch[k] === undefined || patch[k] === null) delete o[k]
        else o[k] = patch[k]
    }
    if (Object.keys(o).length === 0) delete mo[moduleKey]
    return true
}

// the same patch, fitted per module by `fit(mk, patch)`, on many modules in one edit (one undo step)
function patchModules(L, keys, patch, fit) {
    for (const mk of keys) patchModule(L, mk, fit ? fit(mk, patch) : patch)
    return keys.length > 0
}

function clearModule(L, moduleKey) {
    if (!(L.moduleOverrides && L.moduleOverrides[moduleKey])) return false
    delete L.moduleOverrides[moduleKey]
    return true
}

function sectionsOf(barId) { return barId === "left" || barId === "right" ? ["top", "center", "bottom"] : ["left", "center", "right"] }
function splitAll(L, barId, split) {
    const b = (L.bars || {})[barId]
    if (!b) return false
    const mo = L.moduleOverrides || (L.moduleOverrides = {})
    if (split && (b.shape === "pill" || b.shape === "notch" || b.shape === "full")) b.shape = "islands"
    for (const sec of sectionsOf(barId)) {
        for (const k of (b[sec] || [])) {
            const mk = barId + "." + sec + "." + k
            if (split) mo[mk] = Object.assign({}, mo[mk] || {}, { split: true })
            else if (mo[mk]) {
                delete mo[mk].split; delete mo[mk].attach
                if (Object.keys(mo[mk]).length === 0) delete mo[mk]
            }
        }
    }
    return true
}

function addExpander(L, bid, sec) {
    const b = (L.bars || {})[bid]
    if (!b) return null
    const used = {}
    for (const s of ["left", "center", "right", "top", "bottom"]) for (const k of (b[s] || [])) used[k] = true
    let key = "expander", n = 2
    while (used[key]) { key = "expander_" + n; n++ }
    const dst = (b[sec] || []).slice(); dst.push(key); b[sec] = dst
    const mk = bid + "." + sec + "." + key
    const mo = L.moduleOverrides || (L.moduleOverrides = {})
    mo[mk] = { modules: ["tray"], trigger: "hover+click", direction: sec === "left" ? "right" : "left",
               openDelayMs: 80, closeDelayMs: 550, glyph: "chevrons", customLabel: "AUX", showCount: true,
               panelStyle: "inherit", peekOnEvents: [], peekHoldMs: 2600 }
    return { key: key, section: sec, moduleKey: mk }
}

function toggleExpanderChild(L, bid, expanderMk, childKey, moveFromBar) {
    H.toggleExpanderChild(L, bid, expanderMk, childKey, moveFromBar)
    return true
}
function toggleNotchChild(L, bid, childKey, moveFromBar) { return !!H.toggleNotchChild(L, bid, childKey, moveFromBar) }
