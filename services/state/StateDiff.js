.pragma library

// StateDiff — factory-default comparison for the settings UI (changed counts, per-row reset).
// The host is the ShellState singleton; defaults come from its state slices.

function defaultsFor(shell) {
    return { theme: shell.defaultTheme, geometry: shell.defaultGeometry, layout: shell.defaultLayout,
             hud: shell.defaultHud, decals: shell.defaultDecals, hypr: shell.defaultHypr }
}

function count(a, b) {
    if (a === b) return 0
    if (a === null || b === null || typeof a !== "object" || typeof b !== "object") return 1
    const keys = {}
    for (const k in a) keys[k] = true
    for (const k in b) keys[k] = true
    let n = 0
    for (const k in keys) n += count(a[k], b[k])
    return n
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
