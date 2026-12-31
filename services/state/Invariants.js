.pragma library

// Invariants — checks the MERGED state domains (after load or a preset), not the files, so a bad preset is caught too.
// fatal: the desktop is unusable (a bar you cannot see or reach). Keep this list short: a false fatal is worse than none.
// warn: odd but usable. note: worth knowing (a look locked the palette, so the wallpaper will not recolour the shell).
// Used by services/StateDoctor.qml (boot check, snapshots) and tools/chameleon-doctor.mjs (offline).

function _num(v) { return typeof v === "number" && isFinite(v) }
function _colour(v) {
    return typeof v === "string" && /^(#([0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})|rgba?\([^)]*\)|[a-z]+)$/.test(v.trim())
}

function check(d) {
    const out = []
    const add = (level, file, path, msg) => out.push({ level: level, file: file, path: path, msg: msg })
    const layout = d.layout || {}, geometry = d.geometry || {}, theme = d.theme || {}, hypr = d.hypr || {}

    const bars = layout.bars || {}
    for (const id of ["top", "bottom"]) {
        const b = bars[id]
        if (!b || b.enabled === false) continue
        if (b.height === undefined) continue
        const bare = b.shape === "notch" && (b.notches || []).some(n => (n.modules || []).length > 0 && n.depth >= 24)     // the notch alone holds the buttons: its bar may be a mere line
        if (!_num(b.height) || b.height < (bare ? 1 : 12)) add("fatal", "layout", "bars." + id + ".height", "bar is " + b.height + " px high: too thin to see or click")
        else if (b.height > 96) add("warn", "layout", "bars." + id + ".height", "bar is " + b.height + " px high")
    }
    if (bars.top && bars.top.enabled === false && bars.bottom && bars.bottom.enabled === false && !layout.penBar)
        add("warn", "layout", "bars", "both bars are off")

    const scopes = [["global", geometry.global || {}]]
    for (const id in (geometry.bars || {})) scopes.push(["bars." + id, geometry.bars[id] || {}])
    for (const [where, g] of scopes) {
        if (g.opacity !== undefined) {
            if (!_num(g.opacity) || g.opacity < 0.1) add("fatal", "geometry", where + ".opacity", "panel opacity " + g.opacity + ": panels are invisible")
            else if (g.opacity < 0.2) add("warn", "geometry", where + ".opacity", "panel opacity " + g.opacity)
        }
        for (const k of ["cornerRadius", "chamferSize", "borderSize"]) {
            if (g[k] === undefined) continue
            if (!_num(g[k])) add("fatal", "geometry", where + "." + k, k + " is not a number: " + JSON.stringify(g[k]))
            else if (g[k] < 0 || g[k] > 64) add("warn", "geometry", where + "." + k, k + " " + g[k] + " is outside 0..64")
        }
    }

    const tokens = theme.tokens || {}
    for (const k in tokens) if (typeof tokens[k] === "string" && /^(#|rgb)/.test(tokens[k]) && !_colour(tokens[k]))
        add("warn", "theme", "tokens." + k, "not a colour: " + tokens[k])
    if (theme.lockPalette === true)
        add("note", "theme", "lockPalette", "a look locked the palette: wallpaper changes do not recolour the shell")
    else if (theme.source === "static")
        add("note", "theme", "source", "wallpaper colours are off (Autogen palette)")

    const gaps = (hypr.general || {})
    for (const k of ["gaps_in", "gaps_out"]) if (gaps[k] !== undefined && _num(gaps[k]) && (gaps[k] < 0 || gaps[k] > 80))
        add("warn", "hypr", "general." + k, k + " " + gaps[k] + " is outside 0..80")
    return out
}

function fatal(findings) { return findings.filter(f => f.level === "fatal") }
function line(f) { return "[" + f.level + "] " + f.file + "." + f.path + ": " + f.msg }
