.pragma library

// Validate every segment before assigning nested compositor configuration.
function safeKey(key) {
    return /^[A-Za-z_][A-Za-z0-9_]*$/.test(key) && ["__proto__", "constructor", "prototype"].indexOf(key) < 0
}
function validPath(key) {
    return typeof key === "string" && key.split(":").every(safeKey)
}
function setNested(tree, key, value) {
    if (!validPath(key)) return false
    const parts = key.split(":")
    let o = tree
    for (let i = 0; i < parts.length - 1; i++) {
        const k = parts[i]
        if (!Object.prototype.hasOwnProperty.call(o, k) || !o[k] || typeof o[k] !== "object" || Array.isArray(o[k])) o[k] = {}
        o = o[k]
    }
    o[parts[parts.length - 1]] = value
    return true
}
function toLua(v) {
    if (v === null || v === undefined) return "nil"
    if (typeof v === "boolean") return v ? "true" : "false"
    if (typeof v === "number") return isFinite(v) ? String(Math.round(v * 1000) / 1000) : "0"
    if (typeof v === "string") return JSON.stringify(v)
    if (Array.isArray(v)) return "{ " + v.map(toLua).join(", ") + " }"
    if (typeof v === "object") {
        return "{ " + Object.keys(v).filter(k => safeKey(k) && v[k] !== null && v[k] !== undefined).map(k => k + " = " + toLua(v[k])).join(", ") + " }"
    }
    return "nil"
}
function cssValue(value) {
    return value !== null && typeof value === "object" ? [value.top, value.right, value.bottom, value.left].join(" ") : value
}
function command(opts, lua, strict) {
    const keys = Object.keys(opts || {}).filter(k => validPath(k) && opts[k] !== undefined && opts[k] !== null)
    if (!lua) return keys.length === 1 ? ["hyprctl", "keyword", keys[0], String(cssValue(opts[keys[0]]))] : []
    const tree = {}
    for (const k of keys) setNested(tree, k, opts[k])
    return keys.length ? ["hyprctl", "eval", strict ? "hl.config(" + toLua(tree) + ")" : "pcall(hl.config, " + toLua(tree) + ")"] : []
}
