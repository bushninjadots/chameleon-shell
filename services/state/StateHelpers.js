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
    // Accessibility, colour fine-tuning and motion are desktop preferences, not preset looks.
    theme.reducedMotion = current.reducedMotion ?? defaults.reducedMotion
    theme.hsl = clone(current.hsl ?? defaults.hsl)
    theme.hudContrast = current.hudContrast ?? defaults.hudContrast
    theme.motion = current.motion ?? defaults.motion
    if (!preset.tokens) theme.tokens = clone(current.tokens ?? defaults.tokens)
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
        for (const key of ["left", "center", "right", "top", "bottom"]) filter(bar, key)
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

// Drop the stored per-bar `unused` list. Nothing reads it: the bar editor (LiveBarEditor.unused, BarDecalsTab.unusedMods)
// derives "not placed" from the layout itself, and the old default seeded "settings" there even when it was placed.
// Kept as a load migration for saved layouts written before 2026-12-02 (dead-code cluster 2).
function normalizeUnused(layout) {
    let changed = false
    if (!layout || typeof layout !== "object") return false
    for (const bar of Object.values(layout.bars || {})) {
        if (!bar || typeof bar !== "object" || !("unused" in bar)) continue
        delete bar.unused
        changed = true
    }
    return changed
}

// layout.weather fed the RadialHub weather tile (tools/weather-fetch.sh); both were removed (69876f3, dead-code cluster 4)
function stripRetiredLayoutKeys(layout) {
    if (!layout || typeof layout !== "object" || !("weather" in layout)) return false
    delete layout.weather
    return true
}

// Full layout migration used on load and preset apply.
function normalizeLayout(layout) {
    const media = stripRetiredMedia(layout)
    const unused = normalizeUnused(layout)
    const retired = stripRetiredLayoutKeys(layout)
    return media || unused || retired
}

// cornerArc was retired with CornerArcWidget (rectilinear-only refactor); dotVisualizer.<bar>.dotMode stopped being read
// when the dot visualiser became playback-only (0fe1bc6). Drop both from saved geometry.
function stripRetiredGeometry(geometry) {
    if (!geometry || typeof geometry !== "object") return false
    let changed = false
    if ("cornerArc" in geometry) { delete geometry.cornerArc; changed = true }
    const dv = geometry.dotVisualizer
    if (dv && typeof dv === "object") {
        for (const bar of Object.values(dv)) {
            if (bar && typeof bar === "object" && "dotMode" in bar) { delete bar.dotMode; changed = true }
        }
    }
    return changed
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
