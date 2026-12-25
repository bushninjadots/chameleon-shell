.pragma library
.import "StateHelpers.js" as H

// RemovedLooks — bars that no longer exist (Faultline, removed 2026-12-25, and its older sibling Daybreak). A saved
// setup that still names one goes to the normal bar with what the person had on it. Pure: tools/removed-looks-check.mjs.

var STYLES = ["daybreak", "faultline"]
function names(layout) { return STYLES.indexOf((layout || {}).barStyle) >= 0 || STYLES.indexOf((layout || {}).skin) >= 0 }

function _get(o, path) { return path.split(".").reduce(function (v, k) { return v === undefined || v === null ? undefined : v[k] }, o) }

// The setup without the removed look, as a preset for ShellState.applyPresetData (which puts back the fonts, colours and
// music player a look replaced, and carries the gamepad and radio buttons over). null = nothing to do.
// state / defs: { geometry, layout, theme }
function without(state, defs) {
    var L = state.layout || {}
    if (!names(L)) return null
    var whole = L.barStyle === "faultline" && L.skin === "faultline"      // the complete look, not one part mixed into another
    var p = { layout: H.clone(L) }
    delete p.layout.inkwell; delete p.layout.lookInkwell
    if (STYLES.indexOf(L.skin) >= 0) p.layout.skin = "none"
    if (STYLES.indexOf(L.barStyle) >= 0) {
        p.layout.barStyle = "classic"
        p.layout.penBar = {}
        p.layout.bars = H.merge(p.layout.bars || {}, { top: { enabled: true } })
    }
    if (!whole) return p
    // the look had no borders anywhere, its own wallpaper and its own locked orange colours
    if (L.wallProcedural === "faultline") { p.layout.wallProcedural = ""; delete p.layout.wallProceduralParams }
    p.geometry = H.clone(state.geometry || {});
    [["global", "border"], ["frame", "activeFrameMode"], ["frame", "unfocusedFrameMode"]].forEach(function (at) {
        var o = p.geometry[at[0]], back = _get(defs.geometry, at.join("."))
        if (!o || o[at[1]] !== "none") return
        if (back === undefined) delete o[at[1]]; else o[at[1]] = back
    })
    var t = state.theme || {}
    if (t.lockPalette === true && String((t.tokens || {}).accentSignal).toUpperCase().slice(1) === "FF6542") {
        p.theme = H.clone(t);
        ["source", "tokens", "lockPalette", "restore", "fonts"].forEach(function (k) { delete p.theme[k] })
    }
    return p
}
