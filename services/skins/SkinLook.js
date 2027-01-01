.pragma library

// SkinLook — what a skin holds, cut into the two parts you can take from it (services/SkinsService.qml). Tests: tools/skins-check.mjs
//   wall: the wallpaper and the colours      { path, theme: {…} }
//   bars: bars, shapes, widgets, windows     { theme, geometry, layout, hud, hypr }
// A setting a skin does not name is at its default. What is about you and not about the look (your place, your text size,
// less motion, privacy, pinned apps, what the pet remembers) is never in a skin and stays as it is when you change.

var WALL_THEME = ["source", "matugenScheme", "mode", "palette", "colorStyle", "hsl", "tokens", "lightTokens", "lockPalette", "restore", "hudContrast"]
var KEEP_THEME = ["reducedMotion", "matugenPath", "fetchAnim", "version"]
var KEEP_LAYOUT = ["clockFormat", "clockTimezone", "wallTransition", "wallTransitionMs", "wallpaperPicker", "wallView", "wallBackdrop",
    "screenProfiles", "pinnedApps", "appImageAutoRegister", "activityTracking", "activityTrackApps", "contextProfile", "contextAdaptVisuals",
    "contextOverrides", "contextAutoPower", "batterySaver", "weather", "mediaOnline", "translationMyMemory", "notifKeep", "dnd", "textSize", "recording",
    "games", "profile", "overviewLook", "settingsLook", "switcherStyle", "version"]
var HUD = ["desktopWidgets", "codingWidgets", "codingWidgetsAuto", "sleeper", "albumInk", "frameWidgets"]
var HYPR = ["decoration", "hyprglass"]
var LOOK_OPTION = /^(decoration:|general:(gaps_|border_size|col[:.]))/       // of the Hyprland options kept in geometry.hyprPersist

function _obj(v) { return v !== null && typeof v === "object" && !Array.isArray(v) }
function clone(v) {
    if (Array.isArray(v)) return v.map(clone)
    if (!_obj(v)) return v
    var out = {}
    for (var k in v) if (k !== "__proto__") out[k] = clone(v[k])
    return out
}
function _only(from, wanted) {
    var out = {}, all = from || {}
    for (var k in all) if (wanted(k)) out[k] = clone(all[k])
    return out
}
function _in(list) { return function (k) { return list.indexOf(k) >= 0 } }
function _isLook(k) { return LOOK_OPTION.test(k) }

// the skin of these settings and this wallpaper
function of(domains, wallpaper) {
    var geometry = _only(domains.geometry, function (k) { return k !== "version" })
    if (geometry.hyprPersist) geometry.hyprPersist = _only(geometry.hyprPersist, _isLook)
    var hud = _only(domains.hud, _in(HUD))
    if (hud.frameWidgets) delete hud.frameWidgets.apps
    return {
        wall: { path: String(wallpaper || ""), theme: _only(domains.theme, _in(WALL_THEME)) },
        bars: {
            theme: _only(domains.theme, function (k) { return WALL_THEME.indexOf(k) < 0 && KEEP_THEME.indexOf(k) < 0 }),
            geometry: geometry,
            layout: _only(domains.layout, function (k) { return KEEP_LAYOUT.indexOf(k) < 0 }),
            hud: hud,
            hypr: _only(domains.hypr, _in(HYPR))
        }
    }
}

// where a skin has something with glass behind it, [x, y, width, height, isBar]: its widgets on this output (width and
// height of the output) and the strips its bars lie in. Dark glass can look just like the dark wallpaper it lay on, so a
// mix cannot find it by looking.
function panels(skin, output, width, height) {
    var hud = skin && skin.bars && skin.bars.hud || {}, layout = skin && skin.bars && skin.bars.layout || {}
    var all = hud.desktopWidgets || {}, list = Array.isArray(all[output]) ? all[output] : [], bars = layout.bars || {}
    var out = list.filter(function (w) { return _obj(w) && w.fill !== "frameless" && w.w > 0 && w.h > 0 }).map(function (w) { return [w.x, w.y, w.w, w.h, false] })
    for (var k in bars) {
        var b = bars[k]
        if (!_obj(b) || !b.enabled || !b.mode || b.mode === "off" || !(b.height > 0)) continue
        var deep = b.height + 2 * (b.gapsOut || 0) + (b.notches || []).reduce(function (most, n) { return Math.max(most, n && n.depth || 0) }, 0), edge = b.edge || k
        out.push(edge === "bottom" ? [0, height - deep, width, deep, true] : edge === "left" ? [0, 0, deep, height, true]
            : edge === "right" ? [width - deep, 0, deep, height, true] : [0, 0, width, deep, true])
    }
    return out
}

// one domain: the keys a part is about come from the skin (missing there: gone, so the default), the others stay
function _swap(now, part, mine) {
    var out = _only(now, function (k) { return !mine(k) })
    for (var k in part || {}) if (mine(k)) out[k] = clone(part[k])
    return out
}

// the settings with the asked parts of a skin put on: { wall: true, bars: true }
function wear(domains, skin, parts) {
    var now = clone(domains), out = { theme: now.theme, geometry: now.geometry, layout: now.layout, hud: now.hud, hypr: now.hypr }
    if (parts.wall && skin.wall) out.theme = _swap(out.theme, skin.wall.theme, _in(WALL_THEME))
    if (!parts.bars || !skin.bars) return out
    var b = skin.bars
    out.theme = _swap(out.theme, b.theme, function (k) { return WALL_THEME.indexOf(k) < 0 && KEEP_THEME.indexOf(k) < 0 })
    var kept = _only((now.geometry || {}).hyprPersist, function (k) { return !_isLook(k) })
    var worn = _only((b.geometry || {}).hyprPersist, _isLook)
    out.geometry = clone(b.geometry || {})
    delete out.geometry.hyprPersist
    for (var k in worn) kept[k] = worn[k]
    if (Object.keys(kept).length) out.geometry.hyprPersist = kept
    out.layout = _swap(now.layout, b.layout, function (k) { return KEEP_LAYOUT.indexOf(k) < 0 })
    out.hud = _swap(now.hud, b.hud, _in(HUD))
    var apps = ((now.hud || {}).frameWidgets || {}).apps
    if (apps && out.hud.frameWidgets) out.hud.frameWidgets.apps = apps
    out.hypr = _swap(now.hypr, b.hypr, _in(HYPR))
    // what the skin changes about the windows is chosen now; what it has like yours stays your own Hyprland configuration's
    var mine = (now.hypr || {}).decoration || {}, theirs = (out.hypr || {}).decoration || {}, owned = (now.hypr || {}).owned
    if (owned && owned.indexOf("*") < 0) {
        out.hypr.owned = owned.slice()
        for (var d in theirs) if (theirs[d] !== mine[d] && owned.indexOf("decoration." + d) < 0) out.hypr.owned.push("decoration." + d)
    }
    return out
}

function _fill(base, over) {                 // like StateHelpers.merge: what is not said is the default
    if (over === undefined) return base
    if (!_obj(base) || !_obj(over)) return over
    var out = {}
    for (var k in base) out[k] = _fill(base[k], over[k])
    for (var j in over) if (!(j in out)) out[j] = over[j]
    return out
}
function _same(a, b) {
    if (a === b) return true
    if (a === null || b === null || typeof a !== "object" || typeof b !== "object" || Array.isArray(a) !== Array.isArray(b)) return false
    for (var k in a) if (!_same(a[k], b[k])) return false
    for (var j in b) if (!(j in a) && b[j] !== undefined) return false
    return true
}

// do two skins look the same? defaults: the settings' defaults, so a setting that came later is not a change
function same(a, b, defaults, part) {
    var d = of(defaults, "")
    if (part !== "bars" && ((a.wall || {}).path !== (b.wall || {}).path || !_same(_fill(d.wall.theme, (a.wall || {}).theme), _fill(d.wall.theme, (b.wall || {}).theme)))) return false
    if (part === "wall") return true
    for (var k in d.bars) if (!_same(_fill(d.bars[k], (a.bars || {})[k]), _fill(d.bars[k], (b.bars || {})[k]))) return false
    return true
}

// a name to begin with: the wallpaper's, made readable; "Skin" when its file name says nothing. Never one that is taken.
function suggest(path, taken) {
    var base = String(path || "").split("/").pop().replace(/\.[^.]*$/, "").replace(/[_\-.\s]+/g, " ").replace(/\b(\d{3,}x\d{3,}|wallpaper|wall|[48]k|uhd|hd)\b/gi, " ").replace(/\s+/g, " ").trim()
    if (base.length < 2 || base.length > 28 || !/[a-zÀ-ɏ]{3}/i.test(base) || /\b(?=[a-z]*\d)(?=\d*[a-z])[a-z\d]{7,}\b/i.test(base)) base = "Skin"
    base = base.charAt(0).toUpperCase() + base.slice(1)
    var name = base, n = 2, used = (taken || []).map(function (t) { return String(t).toLowerCase() })
    while (used.indexOf(name.toLowerCase()) >= 0) name = base + " " + n++
    return name
}

// what is on, in a few words
function describe(skin) {
    var out = [], L = ((skin || {}).bars || {}).layout || {}, G = ((skin || {}).bars || {}).geometry || {}, bars = L.bars || {}
    var shapes = { frameless: "Bare bar", islands: "Islands bar", pill: "Pill bar", notch: "Notch bar", full: "Full-width bar", cutout: "Cutout bar", "pill-only": "Pill only" }
    var top = bars.top || {}
    if (L.barStyle && L.barStyle !== "classic") out.push("Themed bar")
    else if (top.enabled !== false) out.push(shapes[top.shape || "islands"] || "Bar on top")
    var b = bars.bottom || {}
    if (b.mode && b.mode !== "off" && b.enabled !== false) out.push("bar at the bottom")
    if (["left", "right"].some(function (s) { var r = bars[s] || {}; return ["top", "center", "bottom"].some(function (p) { return (r[p] || []).length > 0 }) })) out.push("side bar")
    if ((G.bezel || {}).enabled && G.bezel.mode !== "off") out.push("screen frame")
    var n = 0, w = (((skin || {}).bars || {}).hud || {}).desktopWidgets || {}
    for (var k in w) { var l = Array.isArray(w[k]) ? w[k] : (w[k] || {}).widgets; if (Array.isArray(l)) n = Math.max(n, l.length) }
    if (n) out.push(n === 1 ? "1 widget" : n + " widgets")
    var wall = String(((skin || {}).wall || {}).path || "").split("/").pop()
    return out.join(", ") + (wall ? (out.length ? " · " : "") + wall : "")
}
