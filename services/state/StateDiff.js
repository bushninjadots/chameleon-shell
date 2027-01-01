.pragma library

// StateDiff — factory-default comparison for the settings UI (changed counts, per-row reset).
// The host is the ShellState singleton; defaults come from its state slices.

function defaultsFor(shell) {
    return { theme: shell.defaultTheme, geometry: shell.defaultGeometry, layout: shell.defaultLayout,
             hud: shell.defaultHud, hypr: shell.defaultHypr }
}

function count(a, b) {
    if (a === b) return 0
    if (a === null || b === null || typeof a !== "object" || typeof b !== "object") return 1
    const keys = {}
    for (const k in a) keys[k] = true
    for (const k in b) keys[k] = true
    let n = 0
    for (const k in keys) if (k !== "owned") n += count(a[k], b[k])      // hypr.owned says whose a value is, it is no setting itself
    return n
}

// Auto-revert (RuntimeCustomizer.risky): the leaf paths one change touched, and an undo that puts back only the
// paths still holding what that change wrote. Edits made during the countdown (a palette switch after a preset
// preview, say) survive a revert. Arrays and plain values are leaves; path [] is the whole domain.
function _isObj(v) { return v !== null && typeof v === "object" && !Array.isArray(v) }
function _same(a, b) { return a === b || JSON.stringify(a) === JSON.stringify(b) }
function changedPaths(a, b) {
    const out = []
    const walk = (x, y, path) => {
        if (_same(x, y)) return
        if (!_isObj(x) || !_isObj(y)) { out.push(path); return }
        const keys = {}
        for (const k in x) keys[k] = true
        for (const k in y) keys[k] = true
        for (const k in keys) walk(x[k], y[k], path.concat([k]))
    }
    walk(a, b, [])
    return out
}
function _at(o, path) {
    for (const p of path) { if (!_isObj(o)) return undefined; o = o[p] }
    return o
}
function _put(o, path, v) {
    for (let i = 0; i < path.length - 1; i++) { if (!_isObj(o[path[i]])) o[path[i]] = {}; o = o[path[i]] }
    const k = path[path.length - 1]
    if (v === undefined) delete o[k]; else o[k] = v
}
// before/after: one domain around one risky change; current: a CLONE of the live domain (it is edited and returned)
function revertChange(before, after, current) {
    for (const path of changedPaths(before, after)) {
        if (!_same(_at(current, path), _at(after, path))) continue   // changed again since: the newer edit wins
        if (path.length === 0) return before
        _put(current, path, _at(before, path))
    }
    return current
}

function defaultOf(shell, file, path) {
    let o = defaultsFor(shell)[file]
    if (o === undefined) return undefined
    for (const p of String(path).split(".")) {
        if (o === undefined || o === null) return undefined
        o = o[p]
    }
    return o
}

function isDefault(shell, file, path) {
    const def = defaultOf(shell, file, path)
    let cur = shell.get(file, path)
    if (def === undefined) return cur === undefined
    return JSON.stringify(cur) === JSON.stringify(def)
}
