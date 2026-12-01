.pragma library

function clone(v) {
    if (v === null || typeof v !== "object") return v
    if (Array.isArray(v)) {
        const out = new Array(v.length)
        for (let i = 0; i < v.length; i++) out[i] = clone(v[i])
        return out
    }
    const out = {}
    for (const k in v) {
        if (Object.prototype.hasOwnProperty.call(v, k)) out[k] = clone(v[k])
    }
    return out
}

function merge(base, over) {
    if (over === null || typeof over !== "object" || Array.isArray(over))
        return over === undefined ? clone(base) : clone(over)
    const out = (base && typeof base === "object" && !Array.isArray(base)) ? clone(base) : {}
    for (const k in over) {
        if (Object.prototype.hasOwnProperty.call(over, k))
            out[k] = (k in out) ? merge(out[k], over[k]) : clone(over[k])
    }
    return out
}

// Palette settings belong to the desktop, even when a preset supplies its own theme.
function mergePresetTheme(defaults, preset, current) {
    const theme = merge(defaults, preset)
    theme.source = current.source === "static" ? "static" : "matugen"
    theme.matugenPath = current.matugenPath ?? defaults.matugenPath
    theme.matugenScheme = current.matugenScheme ?? "auto"
    return theme
}

// Retired bar modules: Media, the barcode stamp, and the telemetry readouts (CPU/MEM meters, CPU/MEM chip,
// SYS.STATUS; removed 2026-12-01). Old presets, saved layouts and copied setups drop them silently.
const RETIRED_MODULES = ["media", "cpumeter", "memmeter", "cpumem", "sysstatus", "barcode"]
function stripRetiredMedia(layout) {
    let changed = false
    if (!layout || typeof layout !== "object") return false
    function filter(owner, key) {
        const values = owner?.[key]
        if (!Array.isArray(values) || !values.some(value => RETIRED_MODULES.includes(value))) return
        owner[key] = values.filter(value => !RETIRED_MODULES.includes(value))
        changed = true
    }
    for (const bar of Object.values(layout.bars || {})) {
        for (const key of ["left", "center", "right", "top", "bottom", "unused"]) filter(bar, key)
        for (const bay of Array.isArray(bar?.notches) ? bar.notches : []) filter(bay, "modules")
        filter(bar?.notchMotion, "modules")
    }
    for (const cid of ["tl", "tr", "bl", "br"]) filter(layout.corners, cid)
    const overrides = layout.moduleOverrides || {}
    for (const key of Object.keys(overrides)) {
        if (RETIRED_MODULES.some(r => key.endsWith("." + r))) {
            delete overrides[key]
            changed = true
        } else {
            filter(overrides[key], "modules")
        }
    }
    return changed
}

// Drop modules from `unused` that are already placed in a section or notch bay. Older defaults seeded
// "settings" in both `right` and `unused`; the editor computes unused dynamically, so the stored list is only clutter.
function normalizeUnused(layout) {
    let changed = false
    if (!layout || typeof layout !== "object") return false
    for (const bar of Object.values(layout.bars || {})) {
        if (!bar || typeof bar !== "object" || !Array.isArray(bar.unused)) continue
        const placed = new Set()
        for (const section of ["left", "center", "right", "top", "bottom"])
            if (Array.isArray(bar[section])) for (const key of bar[section]) placed.add(key)
        for (const cid of ["tl", "tr", "bl", "br"])
            if (Array.isArray((layout.corners || {})[cid])) for (const key of layout.corners[cid]) placed.add(key)
        if (Array.isArray(bar.notches)) for (const bay of bar.notches)
            if (bay && Array.isArray(bay.modules)) for (const key of bay.modules) placed.add(key)
        const next = bar.unused.filter(key => !placed.has(key))
        if (next.length !== bar.unused.length) {
            bar.unused = next
            changed = true
        }
    }
    return changed
}

// Full layout migration used on load and preset apply.
function normalizeLayout(layout) {
    const media = stripRetiredMedia(layout)
    const unused = normalizeUnused(layout)
    return media || unused
}

// cornerArc was retired with CornerArcWidget (rectilinear-only refactor); drop stale persisted keys.
function stripRetiredGeometry(geometry) {
    if (!geometry || typeof geometry !== "object" || !("cornerArc" in geometry)) return false
    delete geometry.cornerArc
    return true
}

// Drop now-empty plain-object ancestors after an unset, so deleting moduleOverrides.x.y.z leaves no `{x:{y:{z:{}}}}`.
function pruneEmpty(obj, parts) {
    for (let i = parts.length - 2; i >= 0; i--) {
        let parent = obj
        for (let j = 0; j < i && parent; j++) parent = parent[parts[j]]
        if (!parent) break
        const child = parent[parts[i]]
        if (!child || typeof child !== "object" || Array.isArray(child) || Object.keys(child).length > 0) break
        delete parent[parts[i]]
    }
}
