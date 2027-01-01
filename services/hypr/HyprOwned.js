.pragma library
.import "HyprOptions.js" as Options
.import "../state/StateHelpers.js" as H

// HyprOwned — which Hyprland options are ours to write. chameleon-runtime.lua is loaded after the user's own configuration, so
// whatever stands in it wins: only what was chosen in the shell belongs there. hypr.owned lists those paths; a settings file
// from before the list says "*" (everything, as it was; StateRepair.migrateRetired). What a look set (hypr.presetSet) counts too.
// An option that is not ours shows what Hyprland has now (adopt), and is never written back.

var ALL = "*"
// state path (hypr.json) -> Hyprland option
var OPTIONS = {
    "layout": "general:layout", "vrr": "misc:vrr", "animations.enabled": "animations:enabled",
    "scrolling.direction": "scrolling:direction", "scrolling.column_width": "scrolling:column_width",
    "scrolling.fullscreen_on_one_column": "scrolling:fullscreen_on_one_column", "scrolling.focus_fit_method": "scrolling:focus_fit_method",
    "scrolling.follow_focus": "scrolling:follow_focus", "scrolling.wrap_focus": "scrolling:wrap_focus",
    "scrolling.explicit_column_widths": "scrolling:explicit_column_widths",
    "dwindle.preserve_split": "dwindle:preserve_split", "master.mfact": "master:mfact", "master.orientation": "master:orientation",
    "decoration.gaps_in": "general:gaps_in", "decoration.border_size": "general:border_size",
    "decoration.rounding": "decoration:rounding", "decoration.rounding_power": "decoration:rounding_power",
    "decoration.active_opacity": "decoration:active_opacity", "decoration.inactive_opacity": "decoration:inactive_opacity",
    "decoration.dim_inactive": "decoration:dim_inactive", "decoration.dim_strength": "decoration:dim_strength",
    "decoration.blur_enabled": "decoration:blur:enabled", "decoration.blur_size": "decoration:blur:size",
    "decoration.blur_passes": "decoration:blur:passes", "decoration.blur_vibrancy": "decoration:blur:vibrancy",
    "decoration.blur_noise": "decoration:blur:noise", "decoration.blur_xray": "decoration:blur:xray"
}
var WHOLE = ["vrr", "scrolling.focus_fit_method", "decoration.border_size", "decoration.rounding", "decoration.blur_size", "decoration.blur_passes"]

function all(h) { return ((h || {}).owned || []).indexOf(ALL) >= 0 }
function owns(h, path) {
    if (all(h) || ((h || {}).owned || []).indexOf(path) >= 0) return true
    var d = /^decoration\.(.+)$/.exec(path)
    return Boolean(d) && Object.prototype.hasOwnProperty.call((h || {}).presetSet || {}, d[1])
}
function adds(h, path) { return path !== "owned" && !/^owned\./.test(path) && !owns({ owned: (h || {}).owned }, path) }
function own(h, paths) {
    var list = [].concat(paths).filter(function (p) { return adds(h, p) })
    return list.length ? Object.assign({}, h, { owned: ((h || {}).owned || []).concat(list) }) : h
}

function at(o, path) { return path.split(".").reduce(function (v, k) { return v === null || v === undefined ? undefined : v[k] }, o) }
function typed(path, value, like) {
    if (typeof like === "boolean") return Boolean(value)
    if (typeof like !== "number") return String(value)
    var n = Number(value)
    return !isFinite(n) ? like : WHOLE.indexOf(path) >= 0 ? Math.round(n) : n
}
// the options of the runtime file: { general: { … }, decoration: { … } }
function tree(h, defaults) {
    var out = {}
    for (var path in OPTIONS) if (owns(h, path)) {
        var like = at(defaults, path), v = at(h, path)
        Options.setNested(out, OPTIONS[path], typed(path, v === undefined || v === null ? like : v, like))
    }
    // everything was ours before there was a list: these two came with it and never had a switch
    if (all(h)) { Options.setNested(out, "input:mouse_refocus", false); Options.setNested(out, "misc:focus_on_activate", true) }
    return out
}

// one reply of `hyprctl -j getoption`, as the value the settings file would hold; undefined when it says nothing usable
function reply(r, like) {
    if (!r || typeof r !== "object") return undefined
    var v = r.bool !== undefined ? r.bool : r.int !== undefined ? r.int : r.float !== undefined ? r.float : r.str
    if (v === undefined) v = r.css !== undefined ? r.css : r.custom                     // gaps: "20 20 20 20", or four numbers that differ
    if (v === undefined || v === null || v === "[[EMPTY]]" || String(v).trim() === "") return undefined
    if (typeof like === "boolean") return typeof v === "string" ? undefined : Boolean(v)
    if (typeof like !== "number") return typeof v === "string" && v ? v : undefined
    var parts = String(v).trim().split(/\s+/).map(Number)
    return parts.every(function (n) { return isFinite(n) && n === parts[0] }) ? Math.round(parts[0] * 1000) / 1000 : undefined
}
// h with what Hyprland has for the options that are not ours; the same object when nothing differs. skip: paths to leave
function adopt(h, defaults, replies, skip) {
    var out = null
    for (var path in OPTIONS) {
        if (owns(h, path) || (skip || []).indexOf(path) >= 0) continue
        var v = reply(replies[OPTIONS[path]], at(defaults, path))
        if (v === undefined || v === at(h, path)) continue
        if (!out) out = H.clone(h)
        var keys = path.split("."), last = keys.pop(), o = keys.reduce(function (node, k) { return node[k] || (node[k] = {}) }, out)
        o[last] = v
    }
    return out || h
}
