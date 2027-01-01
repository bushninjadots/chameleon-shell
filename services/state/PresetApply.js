.pragma library
.import "StateHelpers.js" as H

// PresetApply — what a preset turns the live domains into. Pure: takes the preset, the current domains and the
// defaults, returns only the domains the preset touches ({ geometry?, layout?, theme?, hud? }); ShellState assigns
// and saves them. Preferences that live outside presets are carried over (bezel lock, Hypr border/persist, the dot
// visualiser, the LAYOUT_PREFS keys, the music player, the pinned module); the theme merge (palette lock and
// restore) is StateHelpers.mergePresetTheme.

var LAYOUT_PREFS = ["clockFormat", "clockTimezone", "wallTransition", "wallTransitionMs", "wallpaperPicker", "wallView", "wallBackdrop", "screenProfiles", "pinnedApps", "appImageAutoRegister", "activityTracking", "activityTrackApps", "contextProfile", "contextAdaptVisuals", "contextOverrides", "activityPill", "weather", "appDock", "shadows",
    // privacy and behaviour, the ink and launcher choices, desktop extras
    "mediaOnline", "translationMyMemory", "dnd", "contextAutoPower", "batterySaver", "launcherStyle", "launcherSilk", "launcherBackdrop", "inkLevel", "inkBackdrop", "inkGlyph", "pointerInk",
    "arrivalMode", "arrivalIntensity", "overviewInk", "overviewLook", "settingsLook", "switcherStyle", "profile", "deskWidgets", "deskHud", "inkline", "textSize", "recording", "games", "pointer", "hotCorners", "startApps"]

// The music player (layout.inkwell) is personal, but some looks turn it on or move it. Only the keys a look names change;
// lookInkwell remembers what they were, and the next look puts them back unless you changed them since.
function inkwellFor(next, p, cur) {
    const mine = H.clone(cur.inkwell || {}), last = cur.lookInkwell
    if (last && last.set && last.was)
        for (const k of Object.keys(last.set)) if (_same(mine[k], last.set[k])) { if (last.was[k] === undefined) delete mine[k]; else mine[k] = H.clone(last.was[k]) }
    delete next.lookInkwell
    if (p.inkwell) {
        const was = {}
        for (const k of Object.keys(p.inkwell)) if (mine[k] !== undefined) was[k] = H.clone(mine[k])
        next.lookInkwell = { set: H.clone(p.inkwell), was: was }
    }
    next.inkwell = H.merge(H.merge(next.inkwell, mine), p.inkwell || {})
}

function geometryFor(p, cur, def) {
    const keep = (cur.bezel || {}).lockAcrossPresets === true ? H.clone(cur) : null
    const prefs = {}
    if (cur.hyprPersist !== undefined) prefs.hyprPersist = H.clone(cur.hyprPersist)
    if (cur.hyprBorder !== undefined) prefs.hyprBorder = H.clone(cur.hyprBorder)
    const g = H.merge(def, Object.assign(prefs, { dotVisualizer: cur.dotVisualizer }, p))
    if (keep) { g.bezel = keep.bezel; if ((p.bezel || {}).frameModes) g.bezel.frameModes = H.clone(p.bezel.frameModes)      // how the bars sit in it belongs to the look
        if (keep.frameMusic) g.frameMusic = keep.frameMusic }   // moving with music is part of the frame
    H.stripRetiredGeometry(g)
    return g
}

function layoutFor(p, cur, def) {
    if (p.reactor) { p = H.clone(p); H.migrateDial(p) }              // a look saved while the music dial existed
    if (cur.reactor || cur.lookReactor) { cur = H.clone(cur); H.migrateDial(cur) }
    const pinPlace = H.findPinned(cur)
    const pinOverride = pinPlace ? H.clone(((cur.moduleOverrides || {})[H.pinnedKey(pinPlace)]) || null) : null
    if (pinOverride) delete pinOverride.split                          // an island of its own or not: the look decides
    const next = H.merge(def, p)
    for (const key of LAYOUT_PREFS)
        if (p[key] === undefined && cur[key] !== undefined) next[key] = H.clone(cur[key])
    if (next.inkwell || cur.inkwell) inkwellFor(next, p, cur)
    H.carryPinned(next, pinPlace, pinOverride)
    H.carryGames(next, cur)
    H.normalizeLayout(next)
    return next
}

// Window options a look may set (state hypr.decoration, the SYS.CFG › WINDOWS values). The tiling layout, scrolling
// and animations stay personal. A value you set yourself always wins: a look only changes a key that is still at its
// default or still holds what the previous look wrote (hypr.presetSet); switching to a look that does not name such a
// key puts it back to the default, so one look's gaps do not linger in the next.
var HYPR_KEYS = ["gaps_in", "gaps_out", "rounding", "rounding_power", "border_size", "blur_enabled", "blur_size",
                 "blur_passes", "blur_vibrancy", "blur_noise", "blur_xray",
                 "shadow_enabled", "active_opacity", "inactive_opacity", "dim_inactive", "dim_strength"]

function _same(a, b) { return a === b || JSON.stringify(a) === JSON.stringify(b) }
function hyprFor(p, cur, def) {
    const out = H.clone(cur || {})
    const de = out.decoration = Object.assign({}, out.decoration || {})
    const defDe = (def || {}).decoration || {}
    const last = out.presetSet || {}
    const want = (p || {}).decoration || {}
    const nextSet = {}
    for (const k of HYPR_KEYS) {
        const named = Object.prototype.hasOwnProperty.call(want, k)
        const atDefault = de[k] === undefined || _same(de[k], defDe[k])
        const fromLastLook = Object.prototype.hasOwnProperty.call(last, k) && _same(de[k], last[k])
        if (!atDefault && !fromLastLook) continue   // the user's own value
        if (named) { de[k] = H.clone(want[k]); nextSet[k] = H.clone(want[k]) }
        else if (fromLastLook) { if (defDe[k] === undefined) delete de[k]; else de[k] = H.clone(defDe[k]) }
    }
    if (Object.keys(nextSet).length) out.presetSet = nextSet; else delete out.presetSet
    return out
}
function unknownHyprKeys(p) { return Object.keys(((p || {}).decoration) || {}).filter(k => HYPR_KEYS.indexOf(k) < 0) }

// cur / def: { geometry, layout, theme, hud, hypr }
function apply(p, cur, def) {
    const out = {}
    if (p.geometry) out.geometry = geometryFor(p.geometry, cur.geometry || {}, def.geometry)
    if (p.layout) out.layout = layoutFor(p.layout, cur.layout || {}, def.layout)
    if (p.theme) out.theme = H.mergePresetTheme(def.theme, p.theme, cur.theme || {})
    if (p.hud) out.hud = H.merge(def.hud, p.hud)
    // a whole look (it has a layout) or one with window options; a colour set alone ({ theme }) leaves windows alone
    if (p.hypr || (p.layout && cur.hypr && cur.hypr.presetSet)) {
        const next = hyprFor(p.hypr, cur.hypr, def.hypr)
        if (!_same(next, cur.hypr)) out.hypr = next
    }
    return out
}
