.pragma library
// MatugenPalette — validate a Matugen palette file before Theme uses it.
// clean(raw, tokenKeys) -> { data } with only known tokens as #rrggbb[aa], or { error } (the previous palette stays).
function clean(raw, tokenKeys) {
    try {
        if (raw.length > 262144) throw new Error("palette too large")
        const doc = JSON.parse(raw)
        if (!doc || typeof doc !== "object" || Array.isArray(doc)) throw new Error("invalid palette")
        const pick = src => {
            const out = {}
            for (const key of tokenKeys) {
                const v = src[key] ?? (src.colors || {})[key]
                if (v === undefined) continue
                if (typeof v !== "string" || !/^#[0-9a-f]{6}([0-9a-f]{2})?$/i.test(v)) throw new Error("invalid token " + key)
                out[key] = v
            }
            return out.chassisBase && out.textPrimary ? out : null
        }
        const out = pick(doc)
        if (!out) throw new Error("missing core palette tokens")
        // the light-mode set (theme.mode light / auto): same keys under "light"; an incomplete one is dropped
        if (doc.light && typeof doc.light === "object" && !Array.isArray(doc.light)) {
            const light = pick(doc.light)
            if (light) out.light = light
        }
        return { data: out }
    } catch (e) { return { error: String(e) } }
}
