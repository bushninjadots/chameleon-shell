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
