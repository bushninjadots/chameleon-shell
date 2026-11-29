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

// Old presets and copied setups can still contain the retired bar Media module.
function stripRetiredMedia(layout) {
    let changed = false
    function filter(owner, key) {
        const values = owner?.[key]
        if (!Array.isArray(values) || !values.includes("media")) return
        owner[key] = values.filter(value => value !== "media")
        changed = true
    }
    for (const bar of Object.values(layout.bars || {})) {
        for (const key of ["left", "center", "right", "unused"]) filter(bar, key)
        for (const bay of Array.isArray(bar?.notches) ? bar.notches : []) filter(bay, "modules")
        filter(bar?.notchMotion, "modules")
    }
    const overrides = layout.moduleOverrides || {}
    for (const key of Object.keys(overrides)) {
        if (key.endsWith(".media")) {
            delete overrides[key]
            changed = true
        } else {
            filter(overrides[key], "modules")
        }
    }
    return changed
}
