.pragma library
// MatugenPalette — validate a Matugen palette file before Theme uses it.
// clean(raw, tokenKeys) -> { data } with only known tokens as #rrggbb[aa], or { error } (the previous palette stays).
function clean(raw, tokenKeys) {
    try {
        if (raw.length > 262144) throw new Error("palette too large")
        const doc = JSON.parse(raw)
        if (!doc || typeof doc !== "object" || Array.isArray(doc)) throw new Error("invalid palette")
        const out = {}
        for (const key of tokenKeys) {
            const v = doc[key] ?? (doc.colors || {})[key]
            if (v === undefined) continue
            if (typeof v !== "string" || !/^#[0-9a-f]{6}([0-9a-f]{2})?$/i.test(v)) throw new Error("invalid token " + key)
            out[key] = v
        }
        if (!out.chassisBase || !out.textPrimary) throw new Error("missing core palette tokens")
        return { data: out }
    } catch (e) { return { error: String(e) } }
}
