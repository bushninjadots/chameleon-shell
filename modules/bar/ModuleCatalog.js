.pragma library
// ModuleCatalog — one list of bar module keys + display names, and the pure layout edits that move a module
// between bar sections (left/center/right) and notch bays. Callers pass a CLONED layout (ShellState.clone)
// and assign the result back; nothing here touches ShellState.

var names = {
    workspaces: "WORKSPACES", clock: "CLOCK", net: "NETWORK", volume: "VOLUME", settings: "SETTINGS",
    audiometer: "AUDIO METER", visualizer: "VISUALISER", notifications: "NOTIFICATIONS",
    tray: "SYSTEM TRAY", layout: "TILING LAYOUT", herdr: "HERDR AGENTS", updates: "UPDATES", shot: "SCREENSHOT", record: "RECORD", bento: "CONTROL CENTER", expander: "FOLDING GROUP", player: "MEDIA PLAYER", stash: "STASH BOX", pinned: "PINNED APPS", launcher: "LAUNCHER", battery: "BATTERY", title: "WINDOW TITLE", overview: "OVERVIEW", privacy: "PRIVACY", notes: "NOTES", lofi: "LOFI", context: "CONTEXT", weather: "WEATHER", kblayout: "KEYBOARD LAYOUT", drives: "USB DRIVES", tasks: "TASK MANAGER", displays: "DISPLAYS", colorpick: "COLOR PICKER", power: "POWER", games: "GAMES"
}
var sections = ["left", "center", "right"]
var verticalSections = ["top", "center", "bottom"]
var cornerIds = ["tl", "tr", "bl", "br"]
var barIds = ["top", "bottom", "left", "right"]
var newNotch = { pos: 0.5, width: 260, depth: 24, slope: 24, radius: 0 }
var moduleChamferMax = 8 // AdaptiveContainer's island chassis clamps the cut to 8 px.
var moduleEdges = [ { v: "inherit", t: "AS THE BAR" }, { v: "floating", t: "FLOAT" }, { v: "flush", t: "FLUSH" }, { v: "notch", t: "NOTCH" } ]
var expanderDirections = [ { v: "left", t: "← LEFT" }, { v: "right", t: "RIGHT →" }, { v: "both", t: "↔ BOTH" }, { v: "shelf", t: "↕ SHELF" } ]

function choices(values) {
    return [{ v: "", t: "AUTO" }].concat(values.map(v => ({
        v: v, t: v === "parallelogram" ? "SLANT" : v === "chamfer" ? "CUT" : v.toUpperCase().replace("-", " ")
    })))
}

var borderTitles = { hairline: "HAIRLINE", "double-bevel": "BEVEL" }
// colour names in plain words (prism = the wallpaper colour; signal = the accent; nominal = the OK green)
var colorTitles = { prism: "WALLPAPER", signal: "ACCENT", nominal: "OK", hairline: "GREY", muted: "DIM", secondary: "SOFT", text: "TEXT", warning: "WARN" }
function colorChoices(values) { return choices(values).map(o => ({ v: o.v, t: colorTitles[o.v] || o.t })) }
var styleOptions = {
    fill: choices(["solid", "glass", "gradient", "tinted", "none"]),
    border: choices(["hairline", "double-bevel", "stepped", "accent", "glow", "dashed", "none"]).map(o => ({
        v: o.v, t: borderTitles[o.v] || o.t
    })),
    // a STEPPED border's steps (components/StepHost.qml)
    stepShape: [{ v: "original", t: "ORIGINAL" }, { v: "deeper", t: "DEEPER" }, { v: "double", t: "DOUBLE" }, { v: "drop", t: "DROP" }, { v: "three", t: "THREE STEPS" }],
    stepShow: [{ v: "line", t: "JUST THE STEP" }, { v: "workspaces", t: "FOLLOW WORKSPACE" }, { v: "music", t: "MUSIC" }, { v: "open", t: "OPENS BY ITSELF" }, { v: "battery", t: "BATTERY" }, { v: "volume", t: "VOLUME" },
        { v: "cpu", t: "CPU" }, { v: "song", t: "SONG" }, { v: "day", t: "THE DAY" }],
    accent: colorChoices(["prism", "signal", "nominal", "text", "muted"]),
    borderColor: colorChoices(["prism", "hairline", "signal", "nominal", "text", "muted"]),
    textColor: colorChoices(["text", "secondary", "muted", "signal", "nominal"]),
    // the look of the buttons on a bar (Plates.js)
    buttonStyle: [{ v: "", t: "LIKE THE BAR" }, { v: "tile", t: "CUT TILE" }, { v: "glass", t: "GLASS DROP" }, { v: "blade", t: "BLADE" }, { v: "disc", t: "SOLID DISC" }, { v: "key", t: "KEY CAP" },
        { v: "light", t: "LIGHT LINE" }, { v: "segments", t: "SEGMENTS" }, { v: "outline", t: "OUTLINE PILL" }],
    density: [{ v: "", t: "AUTO" }, { v: "icon", t: "ICONS ONLY" }, { v: "compact", t: "SHORT" }, { v: "full", t: "FULL" }],
    shapeOverride: choices(["pill", "chamfer", "square", "parallelogram"])
}

// the two choices of a stepped border: key, caption, what it is when unset
var stepStyles = [{ k: "stepShape", t: "Shape of the step", d: "original" }, { k: "stepShow", t: "What the step does", d: "line" }]

var quickLooks = [
    { t: "GLASS", hint: "Floating glass pill", patch: { split: true, attach: "floating", fill: "glass", border: "hairline", cornerRadius: 999, chamferSize: 0 } },
    { t: "NOTCH", hint: "Hangs from the screen edge, with cut corners", patch: { split: true, attach: "notch", fill: "solid", border: "accent", cornerRadius: 0, chamferSize: 8 } },
    { t: "COCKPIT", hint: "Floating island with a double line and cut corners", patch: { split: true, attach: "floating", fill: "solid", border: "double-bevel", cornerRadius: 0, chamferSize: 8 } },
    { t: "FRAMELESS", hint: "Straight on the wallpaper, no background or border", patch: { split: true, attach: "floating", fill: "none", border: "none" } }
]

var placeNames = { left: "LEFT", center: "CENTER", right: "RIGHT", top: "TOP", bottom: "BOTTOM", tl: "TOP LEFT", tr: "TOP RIGHT", bl: "BOTTOM LEFT", br: "BOTTOM RIGHT" }

function expanderWidth(span, direction, override) {
    if (Number(override) > 0) return Math.max(120, Number(override))
    const fraction = direction === "shelf" ? 0.9 : direction === "both" ? 0.34 : 0.44
    return Math.max(140, Math.min(520, (span > 0 ? span : 1920) * fraction))
}

var registry = {
    workspaces: "bar/WorkspacesModule.qml", clock: "bar/ClockModule.qml", net: "bar/NetModule.qml",
    volume: "bar/VolumeModule.qml", settings: "bar/SettingsModule.qml",
    audiometer: "bar/AudioMeterModule.qml",
    visualizer: "bar/VisualizerModule.qml", notifications: "bar/NotificationsModule.qml",
    tray: "bar/TrayModule.qml", layout: "bar/LayoutModule.qml", herdr: "bar/HerdrModule.qml",
    updates: "bar/UpdatesModule.qml", shot: "bar/ShotModule.qml", record: "bar/RecordModule.qml",
    bento: "bar/BentoModule.qml", expander: "bar/ExpanderModule.qml", player: "bar/PlayerModule.qml", stash: "bar/StashModule.qml", pinned: "bar/PinnedAppsModule.qml",
    launcher: "bar/LauncherModule.qml", battery: "bar/BatteryModule.qml", title: "bar/TitleModule.qml",
    overview: "bar/OverviewModule.qml", privacy: "bar/PrivacyModule.qml",
    notes: "bar/NotesModule.qml", lofi: "bar/LofiModule.qml", context: "bar/ContextModule.qml",
    weather: "bar/WeatherModule.qml", kblayout: "bar/KbLayoutModule.qml", drives: "bar/DrivesModule.qml",
    tasks: "bar/TasksModule.qml", displays: "bar/DisplayModule.qml", colorpick: "bar/ColorPickModule.qml",
    power: "bar/PowerModule.qml", games: "bar/GamesModule.qml"
}

// Default launchers shown by the pinned module until the person edits the list in the customizer.
var defaultPinnedApps = ["kitty", "zen", "antigravity-ide", "org.kde.dolphin", "herdr-app"]
var maxPinnedApps = 5
// modules with their own options panel (modules/customizer/ModuleOptions.qml: live editor + SYS.CFG)
var optionKeys = ["pinned", "player", "overview", "workspaces", "clock", "weather"]

// One policy for every reader: absent -> defaults, then filter junk and duplicates and cap the list.
function pinnedApps(ov) {
    var src = ov && Array.isArray(ov.apps) ? ov.apps : defaultPinnedApps
    var out = []
    for (var i = 0; i < src.length && out.length < maxPinnedApps; i++) {
        var id = src[i]
        if (typeof id !== "string" || id.length === 0 || out.indexOf(id) >= 0) continue
        out.push(id)
    }
    return out
}
function resolveModuleSource(k) {
    if (!k) return ""
    if (registry[k]) return registry[k]
    if (k === "expander" || (typeof k === "string" && k.indexOf("expander_") === 0)) return "bar/ExpanderModule.qml"
    return ""
}

function keys() { return Object.keys(names).filter(function (k) { return k !== "expander" }) }
function label(k) { return names[k] || String(k).toUpperCase() }
function isVerticalBar(barId) { return barId === "left" || barId === "right" }
function sectionsFor(barId) { return isVerticalBar(barId) ? verticalSections : sections }
// One key format for every host: bar sections are "<bar>.<section>.<module>", corners are "corner.<id>.<module>".
function keyOf(barId, section, key) {
    if (cornerIds.indexOf(section) >= 0) return "corner." + section + "." + key
    return barId + "." + section + "." + key
}
function parseKey(mk) {
    var p = String(mk || "").split(".")
    if (p[0] === "corner" && p.length >= 3) return { corner: p[1], section: p[1], key: p[2] }
    if (p.length >= 3) return { barId: p[0], section: p[1], key: p[2] }
    return null
}

// Where a module currently lives on one bar: { section: "right" } | { bay: 1 } | null
function locate(bar, key, barId) {
    var secs = sectionsFor(barId)
    for (var i = 0; i < secs.length; i++)
        if ((bar[secs[i]] || []).indexOf(key) >= 0) return { section: secs[i] }
    var bays = bar.notches || []
    for (var b = 0; b < bays.length; b++)
        if ((bays[b].modules || []).indexOf(key) >= 0) return { bay: b }
    if (bar.notchMotion && Array.isArray(bar.notchMotion.modules) && bar.notchMotion.modules.indexOf(key) >= 0)
        return { bay: 0 }
    return null
}

// Where a module currently lives across all 4 bars (sections + notch bays) and all 4 corners.
function locateAnywhere(L, key) {
    if (!L || typeof L !== "object") return null
    var bars = L.bars || {}
    for (var i = 0; i < barIds.length; i++) {
        var bid = barIds[i], b = bars[bid]
        if (!b) continue
        var hit = locate(b, key, bid)
        if (hit) { hit.barId = bid; return hit }
    }
    var cs = L.corners || {}
    for (var c = 0; c < cornerIds.length; c++) {
        var cid = cornerIds[c]
        if ((cs[cid] || []).indexOf(key) >= 0) return { corner: cid }
    }
    return null
}

function _renameOverride(L, from, to) {
    if (from === to || !L.moduleOverrides || !L.moduleOverrides[from]) return
    L.moduleOverrides[to] = L.moduleOverrides[from]
    delete L.moduleOverrides[from]
}
function _detach(L, barId, key) {
    var bar = L.bars[barId], at = locate(bar, key, barId)
    if (!at) return ""
    if (bar.notchMotion && Array.isArray(bar.notchMotion.modules) && bar.notchMotion.modules.indexOf(key) >= 0) {
        bar.notchMotion.modules = bar.notchMotion.modules.filter(function (k) { return k !== key })
    }
    if (at.section) { bar[at.section] = bar[at.section].filter(function (k) { return k !== key }); return at.section }
    if (bar.notches && bar.notches[at.bay]) {
        bar.notches[at.bay].modules = (bar.notches[at.bay].modules || []).filter(function (k) { return k !== key })
    }
    return "notch" + at.bay
}

// Move `key` into bay `bayIndex` (from a section or another bay). Per-module overrides follow it.
function placeInBay(L, barId, key, bayIndex) {
    var bar = L.bars[barId], bays = bar.notches || []
    if (!bays[bayIndex]) return L
    var from = _detach(L, barId, key)
    var bay = bays[bayIndex]
    var mods = (bay.modules || []).slice()
    if (mods.indexOf(key) < 0) mods.push(key)
    bay.modules = mods
    bay.depth = Math.max(Number(bay.depth) || 0, 32)
    bay.width = Math.max(Number(bay.width) || 0, 140)
    if (from) _renameOverride(L, barId + "." + from + "." + key, barId + "." + "notch" + bayIndex + "." + key)
    return L
}

// Take `key` out of its bay; back to a bar section when `toSection` is given, otherwise stashed.
function removeFromBay(L, barId, key, toSection) {
    var from = _detach(L, barId, key)
    if (toSection) {
        var bar = L.bars[barId], arr = (bar[toSection] || []).slice()
        if (arr.indexOf(key) < 0) arr.push(key)
        bar[toSection] = arr
        if (from) _renameOverride(L, barId + "." + from + "." + key, barId + "." + toSection + "." + key)
    }
    return L
}

function _detachAnywhere(L, key) {
    var bars = L.bars || (L.bars = {})
    for (var i = 0; i < barIds.length; i++) {
        var bid = barIds[i], b = bars[bid]
        if (!b) continue
        var secs = sectionsFor(bid)
        for (var s = 0; s < secs.length; s++) {
            var arr = b[secs[s]] || []
            if (arr.indexOf(key) >= 0) {
                b[secs[s]] = arr.filter(function (k) { return k !== key })
                return bid + "." + secs[s] + "." + key
            }
        }
        var bays = b.notches || []
        for (var n = 0; n < bays.length; n++) {
            var mods = bays[n].modules || []
            if (mods.indexOf(key) >= 0) {
                bays[n].modules = mods.filter(function (k) { return k !== key })
                if (b.notchMotion && Array.isArray(b.notchMotion.modules))
                    b.notchMotion.modules = b.notchMotion.modules.filter(function (k) { return k !== key })
                return bid + ".notch" + n + "." + key
            }
        }
        if (b.notchMotion && Array.isArray(b.notchMotion.modules) && b.notchMotion.modules.indexOf(key) >= 0) {
            b.notchMotion.modules = b.notchMotion.modules.filter(function (k) { return k !== key })
            return bid + ".notch0." + key
        }
    }
    var cs = L.corners || (L.corners = { tl: [], tr: [], bl: [], br: [] })
    for (var c = 0; c < cornerIds.length; c++) {
        var cid = cornerIds[c], carr = cs[cid] || []
        if (carr.indexOf(key) >= 0) {
            cs[cid] = carr.filter(function (k) { return k !== key })
            return keyOf("", cid, key)
        }
    }
    return ""
}

function _ensureTargetBar(L, bid) {
    var bars = L.bars || (L.bars = {})
    if (!bars[bid]) {
        var vert = bid === "left" || bid === "right"
        bars[bid] = vert
            ? { enabled: true, edge: bid, shape: "islands", attach: "floating", width: 38, gapsOut: 6, islandGap: 8, exclusiveZone: true, notches: [], top: [], center: [], bottom: [] }
            : { enabled: true, edge: bid, mode: bid === "bottom" ? "islands" : "normal", shape: "islands", attach: "floating", height: 32, gapsOut: 6, islandGap: 8, exclusiveZone: true, notches: [], left: [], center: [], right: [] }
    }
    if (bid === "bottom" && (bars.bottom.mode === "off" || !bars.bottom.mode)) {
        bars.bottom.mode = "islands"
        bars.bottom.enabled = true
        bars.bottom.left = []
        bars.bottom.center = []
        bars.bottom.right = []
    }
    return bars[bid]
}

// StateHelpers.thinSeat: the part of a thin-edged bar that takes a button meant for one of its sections, or -1
function thinSeat(bar, section) {
    var at = { left: 0, center: 0.5, right: 1 }[section], bays = (bar && bar.notches) || [], best = -1, far = 9
    if (at === undefined || !(Number(bar.height) < 24) || bar.shape === "islands" || bar.shape === "frameless") return -1
    for (var i = 0; i < bays.length; i++) {
        var n = bays[i], pos = Number(n && n.pos), d = Math.abs((pos > 1 ? pos / 1920 : pos) - at)
        if (Array.isArray(n && n.modules) && n.modules.length && d < far) { best = i; far = d }
    }
    return best
}

// Move `key` anywhere across all 4 bars (left/center/right or top/center/bottom), notch bays, or 4 corners.
function moveModuleAnywhere(L, key, target, insertIdx) {
    if (!L || !key) return L
    var oldKey = _detachAnywhere(L, key)
    if (!target) {
        if (oldKey && L.moduleOverrides && L.moduleOverrides[oldKey]) delete L.moduleOverrides[oldKey]
        return L
    }
    var newKey = "", seat = target.kind === "bar" && L.bars ? thinSeat(L.bars[target.barId], target.section) : -1
    if (seat >= 0) {
        target = { kind: "notch", barId: target.barId, bayIndex: seat }
        var part = L.bars[target.barId].notches[seat]
        part.width = (Number(part.width) || 260) + 44
    }
    if (target.kind === "corner" && cornerIds.indexOf(target.id) >= 0) {
        var cs = L.corners || (L.corners = { tl: [], tr: [], bl: [], br: [] })
        var list = (cs[target.id] || []).filter(function (k) { return k !== key })
        var idx = insertIdx !== undefined && insertIdx >= 0 ? Math.min(insertIdx, list.length) : list.length
        list.splice(idx, 0, key)
        cs[target.id] = list
        newKey = keyOf("", target.id, key)
    } else if (target.kind === "notch" && barIds.indexOf(target.barId) >= 0) {
        var nb = _ensureTargetBar(L, target.barId)
        nb.enabled = true
        var bays = nb.notches || []
        if (bays[target.bayIndex]) {
            var tBay = bays[target.bayIndex]
            var mods = (tBay.modules || []).filter(function (k) { return k !== key })
            mods.push(key)
            tBay.modules = mods
            tBay.depth = Math.max(Number(tBay.depth) || 0, 32)
            tBay.width = Math.max(Number(tBay.width) || 0, 140)
            newKey = target.barId + ".notch" + target.bayIndex + "." + key
        }
    } else if (target.kind === "bar" && barIds.indexOf(target.barId) >= 0) {
        var b = _ensureTargetBar(L, target.barId)
        b.enabled = true      // a module dropped on a bar that is off would vanish; dropping there turns it on
        var validSecs = sectionsFor(target.barId)
        var sec = validSecs.indexOf(target.section) >= 0 ? target.section : validSecs[0]
        var arr = (b[sec] || []).filter(function (k) { return k !== key })
        var sidx = insertIdx !== undefined && insertIdx >= 0 ? Math.min(insertIdx, arr.length) : arr.length
        arr.splice(sidx, 0, key)
        b[sec] = arr
        newKey = target.barId + "." + sec + "." + key
    }
    if (oldKey && newKey && oldKey !== newKey) _renameOverride(L, oldKey, newKey)
    return L
}

// One place along its own bar: swaps with the neighbour, or crosses into the next section at an end. dir -1 | 1.
// Returns { layout, section }, or null when there is nowhere to go (bays and corners are not ordered lists).
function stepModule(L, barId, section, key, dir) {
    var b = ((L || {}).bars || {})[barId], secs = sectionsFor(barId), at = secs.indexOf(section)
    var list = b && at >= 0 ? (b[section] || []).slice() : [], i = list.indexOf(key), j = i + dir
    if (i < 0) return null
    if (j >= 0 && j < list.length) {
        list[i] = list[j]; list[j] = key
        b[section] = list
        return { layout: L, section: section }
    }
    var next = secs[at + dir]
    if (!next) return null
    var target = { kind: "bar", barId: barId, section: next }
    return { layout: moveModuleAnywhere(L, key, target, dir > 0 ? 0 : (b[next] || []).length), section: next }
}

// Whether a module can be seen: placed in a corner or on a bar that is on. A bar that is off keeps its old list.
function isShown(L, key) {
    var bars = (L || {}).bars || {}, on = {}
    barIds.forEach(function (id) { var b = bars[id]; if (b && b.enabled !== false && b.mode !== "off") on[id] = b })      // it may sit on a hidden bar as well
    return Boolean(locateAnywhere({ bars: on, corners: (L || {}).corners }, key))
}

// Modules the add tray offers: every word of the query must start a word of the name or key; names that begin with the
// query come first.
function searchUnused(L, query) {
    var q = String(query || "").trim().toUpperCase(), words = q.split(/\s+/).filter(function (w) { return w })
    var hits = keys().filter(function (k) { return !isShown(L, k) }).filter(function (k) {
        var parts = (label(k) + " " + k.toUpperCase()).split(/\s+/)
        return words.every(function (w) { return parts.some(function (p) { return p.indexOf(w) === 0 }) })
    })
    function first(k) { return q && label(k).indexOf(q) === 0 }
    return hits.filter(first).concat(hits.filter(function (k) { return !first(k) }))
}
