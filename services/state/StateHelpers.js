.pragma library

function safeKey(k) { return k !== "__proto__" && k !== "constructor" && k !== "prototype" }

function clone(v) {
    if (v === null || typeof v !== "object") return v
    if (Array.isArray(v)) {
        const out = new Array(v.length)
        for (let i = 0; i < v.length; i++) out[i] = clone(v[i])
        return out
    }
    const out = {}
    for (const k in v) {
        if (safeKey(k) && Object.prototype.hasOwnProperty.call(v, k)) out[k] = clone(v[k])
    }
    return out
}

function merge(base, over) {
    if (over === null || typeof over !== "object" || Array.isArray(over))
        return over === undefined ? clone(base) : clone(over)
    const out = (base && typeof base === "object" && !Array.isArray(base)) ? clone(base) : {}
    for (const k in over) {
        if (safeKey(k) && Object.prototype.hasOwnProperty.call(over, k))
            out[k] = Object.prototype.hasOwnProperty.call(out, k) ? merge(out[k], over[k]) : clone(over[k])
    }
    return out
}

// Palette settings belong to the desktop, even when a preset supplies its own theme.
function mergePresetTheme(defaults, preset, current) {
    const theme = merge(defaults, preset)
    // Themed looks (Neon Noir, Overcast Relay) set lockPalette: their palette replaces Matugen until another preset
    // is applied, which restores the source and tokens that were active before.
    const was = current.lockPalette ? (current.restore || {}) : { source: current.source, tokens: current.tokens }
    // a locked look that brought its own fonts kept yours in restore (a state saved before that has no record: defaults)
    const kept = (current.restore || {}).fonts
    const fonts = (current.lockPalette && kept !== null ? kept : current.fonts) ?? defaults.fonts
    if (!preset.fonts && fonts) theme.fonts = clone(fonts)
    if (preset.lockPalette) {
        theme.source = "static"
        theme.restore = clone(was)
        theme.restore.fonts = preset.fonts ? clone(fonts) : null   // null: this look left the fonts alone
    } else {
        theme.source = was.source === "static" ? "static" : "matugen"
        delete theme.lockPalette; delete theme.restore
        if (!preset.tokens && current.lockPalette) theme.tokens = clone(was.tokens ?? defaults.tokens)
    }
    theme.matugenPath = current.matugenPath ?? defaults.matugenPath
    theme.matugenScheme = current.matugenScheme ?? "auto"
    theme.mode = current.mode ?? defaults.mode   // light / dark is a desktop preference too
    // Accessibility, colour fine-tuning and motion are desktop preferences, not preset looks.
    theme.reducedMotion = current.reducedMotion ?? defaults.reducedMotion
    theme.windowInk = current.windowInk ?? defaults.windowInk
    theme.windowInkOriginal = current.windowInkOriginal ?? defaults.windowInkOriginal
    theme.windowInkMove = current.windowInkMove ?? defaults.windowInkMove
    theme.windowInkWorkspace = current.windowInkWorkspace ?? defaults.windowInkWorkspace
    if (!preset.lightTokens && current.lightTokens) theme.lightTokens = clone(current.lightTokens)
    theme.fetchAnim = current.fetchAnim ?? defaults.fetchAnim
    theme.glassOptics = ["bevel", "liquid"].includes(current.glassOptics) ? current.glassOptics : defaults.glassOptics
    theme.colorStyle = current.colorStyle ?? defaults.colorStyle
    theme.palette = current.palette === "classic" ? "classic" : defaults.palette
    theme.hsl = clone(current.hsl ?? defaults.hsl)
    theme.hudContrast = current.hudContrast ?? defaults.hudContrast
    theme.motion = current.motion ?? defaults.motion
    if (!preset.tokens && !current.lockPalette) theme.tokens = clone(current.tokens ?? defaults.tokens)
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

// The old RadialHub weather shape is retired; the current WeatherService uses place/units.
function stripRetiredLayoutKeys(layout) {
    if (!layout || typeof layout !== "object" || !("weather" in layout)) return false
    const w = layout.weather
    if (w && typeof w === "object" && !Array.isArray(w) && (typeof w.place === "string" || w.units === "metric" || w.units === "imperial")) return false
    delete layout.weather
    return true
}

// Full layout migration used on load and preset apply.
// Pinned apps is a user preference, not a preset trait: find its placement and carry it into a new layout.
function findPinned(L) {
    const bars = (L && L.bars) || {}
    for (const bid of ["top", "bottom", "left", "right"]) {
        const b = bars[bid]
        if (!b || b.enabled === false || b.mode === "off") continue        // a hidden bar holds nothing
        for (const sec of ["left", "center", "right", "top", "bottom"]) {
            const arr = b[sec]
            if (Array.isArray(arr) && arr.indexOf("pinned") >= 0)
                return { barId: bid, section: sec, index: arr.indexOf("pinned") }
        }
        for (let i = 0; i < (b.notches || []).length; i++)
            if (((b.notches[i] || {}).modules || []).indexOf("pinned") >= 0) return { barId: bid, bay: i }
    }
    for (const id of ["tl", "tr", "bl", "br"])
        if ((((L && L.corners) || {})[id] || []).indexOf("pinned") >= 0) return { corner: id }
    return null
}
// where that module keeps its settings (layout.moduleOverrides): the apps the person picked
function pinnedKey(place) {
    return !place ? "" : place.corner ? "corner." + place.corner + ".pinned" : place.barId + "." + (place.section || "notch" + place.bay) + ".pinned"
}
function carryPinned(next, place, override) {
    if (!place || !next || !next.bars) return next
    const own = findPinned(next)
    if (own) {                               // the look has a place for them: only the person's apps come along
        if (override) (next.moduleOverrides || (next.moduleOverrides = {}))[pinnedKey(own)] = Object.assign({}, next.moduleOverrides[pinnedKey(own)], override)
        return next
    }
    if (place.corner) place = { barId: "top", section: "left", index: 0 }
    const b = next.bars[place.barId]
    if (!b) return next
    if (place.section) {
        const valid = (place.barId === "left" || place.barId === "right")
            ? ["top", "center", "bottom"] : ["left", "center", "right"]
        const sec = valid.indexOf(place.section) >= 0 ? place.section : valid[0]
        const arr = (b[sec] || []).filter(k => k !== "pinned")
        arr.splice(Math.min(place.index, arr.length), 0, "pinned")
        b[sec] = arr
        if (override) {
            const mo = next.moduleOverrides || (next.moduleOverrides = {})
            mo[place.barId + "." + sec + ".pinned"] = override
        }
        return next
    }
    const bays = b.notches || []
    const idx = place.bay >= 0 && bays[place.bay] ? place.bay : 0
    if (!bays[idx]) return next
    bays[idx].modules = (bays[idx].modules || []).filter(k => k !== "pinned").concat(["pinned"])
    return next
}

// The corner music dial (layout.reactor) gave way to Inkwell (layout.inkwell). A saved dial becomes an Inkwell in the same
// place, as big, opened the same way, and on if the dial was on; lookReactor (what a look changed) moves along with it.
// The dial's own choices (its face, its bar's blocks and length) have no counterpart and go. Also turns a write to the old keys into the new ones.
function _dialToInkwell(d) {
    const out = {}
    if (!d || typeof d !== "object" || Array.isArray(d)) return out
    if (typeof d.enabled === "boolean") out.enabled = d.enabled
    if (typeof d.corner === "string") {
        const c = d.corner.toLowerCase(), right = c.indexOf("right") >= 0 || c === "tr" || c === "br", top = c.indexOf("top") >= 0 || c === "tl" || c === "tr"
        out.place = (top ? "top" : "bottom") + (right ? "-right" : "-left")
    }
    if (typeof d.size === "number" && isFinite(d.size)) out.size = Math.max(90, Math.min(260, Math.round(d.size)))
    if (d.trigger === "click" || d.trigger === "hover+click") out.trigger = d.trigger
    return out
}
function migrateDial(layout) {
    if (!layout || typeof layout !== "object" || !("reactor" in layout || "lookReactor" in layout)) return false
    if ("reactor" in layout) {
        const now = _dialToInkwell(layout.reactor)
        if (Object.keys(now).length) layout.inkwell = merge(layout.inkwell || {}, now)
        delete layout.reactor
    }
    const last = layout.lookReactor
    if (last && last.set && last.was && !layout.lookInkwell) layout.lookInkwell = { set: _dialToInkwell(last.set), was: _dialToInkwell(last.was) }
    delete layout.lookReactor
    return true
}

function normalizeLayout(layout) {
    const dial = migrateDial(layout)
    const media = stripRetiredMedia(layout)
    const unused = normalizeUnused(layout)
    const retired = stripRetiredLayoutKeys(layout)
    return seatLoose(layout) || dial || media || unused || retired
}

// A bar whose edge is thinner than a button (Glass Pills, Rounded, Notch) holds its buttons in the parts that hang from it. A
// button in its left, middle or right section would be squashed into the edge: it goes to the nearest part, which grows to fit.
// ModuleCatalog.thinSeat is the same rule for a button placed by hand (layout-edits-check holds the two together).
function thinSeat(bar, section) {
    const at = { left: 0, center: 0.5, right: 1 }[section], bays = (bar && bar.notches) || []
    let best = -1, far = 9
    if (at === undefined || !(Number(bar.height) < 24) || bar.shape === "islands" || bar.shape === "frameless") return -1
    for (let i = 0; i < bays.length; i++) {
        const n = bays[i], pos = Number(n && n.pos), d = Math.abs((pos > 1 ? pos / 1920 : pos) - at)
        if (Array.isArray(n && n.modules) && n.modules.length && d < far) { best = i; far = d }
    }
    return best
}
function seatLoose(layout) {
    let changed = false
    for (const id of ["top", "bottom"]) {
        const bar = ((layout && layout.bars) || {})[id], mo = (layout && layout.moduleOverrides) || {}
        if (!bar || bar.enabled === false || bar.mode === "off") continue
        for (const sec of ["left", "center", "right"]) {
            const loose = Array.isArray(bar[sec]) ? bar[sec] : [], i = loose.length ? thinSeat(bar, sec) : -1
            if (i < 0) continue
            const bay = bar.notches[i], news = loose.filter(k => bay.modules.indexOf(k) < 0)
            bay.modules = bay.modules.concat(news); bay.width = (Number(bay.width) || 260) + 44 * news.length; bar[sec] = []
            for (const k of loose) {
                const from = id + "." + sec + "." + k
                if (mo[from]) { mo[id + ".notch" + i + "." + k] = mo[from]; delete mo[from] }
            }
            changed = true
        }
    }
    return changed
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

// expander bay contents (ShellState.toggleExpanderModule): add or remove childKey in L's override for expanderMk; adding
// it moves the module off the bar's sections, notch bays and notch-motion list unless moveFromBar is false. Mutates L.
function toggleExpanderChild(L, bid, expanderMk, childKey, moveFromBar) {
    var mo = L.moduleOverrides || (L.moduleOverrides = {}), ov = mo[expanderMk] || (mo[expanderMk] = {})
    var cur = Array.isArray(ov.modules) ? ov.modules.slice() : []
    var idx = cur.indexOf(childKey)
    if (idx >= 0) cur.splice(idx, 1)
    else {
        cur.push(childKey)
        if (moveFromBar && L.bars && L.bars[bid]) {
            var b = L.bars[bid], drop = function (k) { return k !== childKey }
            ;["left", "center", "right", "top", "bottom"].forEach(function (s) { if (Array.isArray(b[s])) b[s] = b[s].filter(drop) })
            ;(b.notches || []).forEach(function (bay) { if (Array.isArray(bay.modules)) bay.modules = bay.modules.filter(drop) })
            if (b.notchMotion && Array.isArray(b.notchMotion.modules)) b.notchMotion.modules = b.notchMotion.modules.filter(drop)
        }
    }
    ov.modules = cur
}

// notch-motion contents (ShellState.toggleNotchModule): same rule for bars[bid].notchMotion.modules. false = no such bar.
function toggleNotchChild(L, bid, childKey, moveFromBar) {
    var b = (L.bars || {})[bid]
    if (!b) return false
    var nm = b.notchMotion || (b.notchMotion = {})
    var cur = Array.isArray(nm.modules) ? nm.modules.slice() : []
    var idx = cur.indexOf(childKey)
    if (idx >= 0) cur.splice(idx, 1)
    else {
        cur.push(childKey)
        if (moveFromBar) ["left", "center", "right"].forEach(function (s) { if (Array.isArray(b[s])) b[s] = b[s].filter(function (k) { return k !== childKey }) })
    }
    nm.modules = cur
    return true
}

// The gamepad (module "games") is personal, like the pinned apps: it sits beside the clock, and a look never takes it away
function _moduleLists(L) {   // every list of a layout that can hold a module: [{ bar, holder, key }]
    var out = [];
    ["top", "bottom", "left", "right"].forEach(function (id) {
        var b = (L.bars || {})[id]
        if (!b) return
        var keys = id === "left" || id === "right" ? ["top", "center", "bottom"] : ["left", "center", "right"]
        var faces = b.prism && b.prism.enabled && Array.isArray(b.prism.faces) ? b.prism.faces : []
        faces.forEach(function (f) { if (Array.isArray(f.keys)) out.push({ bar: b, holder: f, key: "keys" }) })
        keys.forEach(function (k) { if (Array.isArray(b[k])) out.push({ bar: b, holder: b, key: k }) });
        (Array.isArray(b.notches) ? b.notches : []).forEach(function (n) { if (n && Array.isArray(n.modules)) out.push({ bar: b, holder: n, key: "modules" }) })
    })
    var corners = L.corners || {};
    ["tl", "tr", "bl", "br"].forEach(function (id) { if (Array.isArray(corners[id])) out.push({ bar: corners, holder: corners, key: id }) })
    return out
}
// `key` is the module and its layout settings alike: "games" (the gamepad)
function onBar(L, key) { return _moduleLists(L).some(function (l) { return l.bar.enabled !== false && l.holder[l.key].indexOf(key) >= 0 }) }
function putOnBar(L, key) {   // beside the clock, else at the start of the first bar's last section; false = nothing to do
    if (onBar(L, key)) return false
    var all = _moduleLists(L).filter(function (l) { return l.bar.enabled !== false })
    all = all.filter(function (l) { return all.some(function (o) { return o.bar === l.bar && o.holder[o.key].length > 0 }) })   // an empty bar is not drawn: never wake it up
    var home = all.find(function (l) { return l.holder[l.key].indexOf("clock") >= 0 }), last = all.filter(function (l) { return l.key === "right" || l.key === "bottom" })[0]
    if (home) home.holder[home.key].splice(home.holder[home.key].indexOf("clock") + 1, 0, key)
    else if (last) last.holder[last.key].unshift(key)
    else return false
    return true
}
function takeOffBar(L, key) {
    if (!onBar(L, key)) return false
    if (L[key]) delete L[key].away
    _moduleLists(L).forEach(function (l) { l.holder[l.key] = l.holder[l.key].filter(function (k) { return k !== key }) })
    return true
}
// a look change: `next` keeps the button `cur` had. A look with no module bar remembers that (<key>.away)
function carry(next, cur, key) {
    if (!next[key] || !(onBar(cur, key) || (cur[key] || {}).away === true)) return
    delete next[key].away
    if (!onBar(next, key) && !putOnBar(next, key)) next[key].away = true
}
function gamesOnBar(L) { return onBar(L, "games") }
function putGamesOnBar(L) { return putOnBar(L, "games") }
function takeGamesOffBar(L) { return takeOffBar(L, "games") }
function carryGames(next, cur) { carry(next, cur, "games") }
