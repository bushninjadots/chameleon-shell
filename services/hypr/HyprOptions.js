.pragma library

// Validate every segment before assigning nested compositor configuration.
function safeKey(key) {
    return /^[A-Za-z_][A-Za-z0-9_]*$/.test(key) && ["__proto__", "constructor", "prototype"].indexOf(key) < 0
}
// Explicit compatibility aliases only; do not reinterpret arbitrary dotted names.
var aliases = {
    "general:col.active_border": "general:col:active_border",
    "general:col.inactive_border": "general:col:inactive_border",
    "plugin:hyprbars:col.text": "plugin:hyprbars:col:text"
}
function canonicalPath(key) {
    return Object.prototype.hasOwnProperty.call(aliases, key) ? aliases[key] : key
}
function legacyPath(key) {
    const k = canonicalPath(key)
    return Object.keys(aliases).find(a => aliases[a] === k) || k
}
function validPath(key) {
    return typeof key === "string" && canonicalPath(key).split(":").every(safeKey)
}
// What a setup from someone else may change in Hyprland: how windows look, move and lie. Everything else can weaken the
// lock screen (misc:session_lock_xray), load a file (decoration:screen_shader), run a command (plugin:hyprbars:on_double_click)
// or take the keyboard away, so the setup's own values for that are left out and yours stay.
var SHARED = new RegExp("^(" + [
    "decoration:(rounding|rounding_power|active_opacity|inactive_opacity|fullscreen_opacity|dim_[a-z_]+|border_part_of_window|(blur|shadow|glow):[a-z_]+)",
    "general:(layout|border_size|gaps_[a-z_]+|float_gaps|resize_on_border|extend_border_grab_area|col:[a-z_]+|snap:[a-z_]+)",
    "(animations|dwindle|master|scrolling):[a-z_]+", "group:col:[a-z_]+", "group:groupbar:[a-z_:]+", "misc:vrr"
].join("|") + ")$")
// the options to keep after an import: { options, left: names that were not taken over }
function shared(theirs, mine) {
    const out = {}, left = [], has = (o, k) => Object.prototype.hasOwnProperty.call(o, k), a = theirs || {}, b = mine || {}
    for (const k in b) if (!SHARED.test(canonicalPath(k))) out[k] = b[k]
    for (const k in a) {
        if (validPath(k) && SHARED.test(canonicalPath(k))) out[k] = a[k]
        else if (!has(b, k) || JSON.stringify(a[k]) !== JSON.stringify(b[k])) left.push(k)
    }
    return { options: out, left: left }
}
function setNested(tree, key, value) {
    if (!validPath(key)) return false
    const parts = canonicalPath(key).split(":")
    let o = tree
    for (let i = 0; i < parts.length - 1; i++) {
        const k = parts[i]
        if (!Object.prototype.hasOwnProperty.call(o, k) || !o[k] || typeof o[k] !== "object" || Array.isArray(o[k])) o[k] = {}
        o = o[k]
    }
    o[parts[parts.length - 1]] = value
    return true
}
var luaReserved = ["and","break","do","else","elseif","end","false","for","function","goto","if","in","local","nil","not","or","repeat","return","then","true","until","while"]
function luaKey(k) { return luaReserved.includes(k) ? "[" + toLua(k) + "]" : k }
function toLua(v) {
    if (v === null || v === undefined) return "nil"
    if (typeof v === "boolean") return v ? "true" : "false"
    if (typeof v === "number") return isFinite(v) ? String(Math.round(v * 1000) / 1000) : "0"
    if (typeof v === "string") return '"' + v.replace(/["\\\x00-\x1f\x7f]/g, c => c === '"' || c === "\\" ? "\\" + c : "\\" + String(c.charCodeAt(0)).padStart(3, "0")) + '"'
    if (Array.isArray(v)) return "{ " + v.map(toLua).join(", ") + " }"
    if (typeof v === "object") {
        return "{ " + Object.keys(v).filter(k => safeKey(k) && v[k] !== null && v[k] !== undefined).map(k => luaKey(k) + " = " + toLua(v[k])).join(", ") + " }"
    }
    return "nil"
}
function cssValue(value) {
    return value !== null && typeof value === "object" ? [value.top, value.right, value.bottom, value.left].join(" ") : value
}
function command(opts, lua, strict) {
    const keys = Object.keys(opts || {}).filter(k => validPath(k) && opts[k] !== undefined && opts[k] !== null)
    if (!lua) return keys.length === 1 ? ["hyprctl", "keyword", legacyPath(keys[0]), String(cssValue(opts[keys[0]]))] : []
    const tree = {}
    for (const k of keys) setNested(tree, k, opts[k])
    return keys.length ? ["hyprctl", "eval", strict ? "hl.config(" + toLua(tree) + ")" : "pcall(hl.config, " + toLua(tree) + ")"] : []
}
