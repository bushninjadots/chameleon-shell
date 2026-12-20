.pragma library

// RulerTicks — the ruler bar's tick marks (BarRulerOverlay). Pure; tools/geometry-check.mjs runs it in node:vm.
// Moved out of Geometry.js (2026-12-20) to keep that file under the components/ JS ceiling.

// Centered tick grid over [a, b]: even count so the span center is always a tick (and always major).
function tickGrid(a, b, pitch, majorEvery) {
    if (!(b > a) || pitch <= 0) return []
    const n = 2 * Math.floor((b - a) / pitch / 2), start = (a + b) / 2 - n * pitch / 2, out = []
    for (let k = 0; k <= n; k++)
        out.push({ pos: Math.round(start + k * pitch), major: majorEvery > 0 && (k - n / 2) % majorEvery === 0 })
    return out
}

// Horizontal strip ticks hanging down from y (the rim row above it). skip: [[x0, x1], …] intervals to avoid.
function stripTicks(a, b, y, pitch, majorEvery, minor, major, skip) {
    const f = v => Math.round(v * 100) / 100
    let d = ""
    for (const t of tickGrid(a, b, pitch, majorEvery)) {
        if ((skip || []).some(s => t.pos >= s[0] && t.pos <= s[1])) continue
        const len = t.major && major > 0 ? major : minor
        d += "M " + f(t.pos + 0.5) + " " + f(y) + " V " + f(y + len) + " "
    }
    return d.trim()
}
