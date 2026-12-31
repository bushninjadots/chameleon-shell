.pragma library
.import "ModuleCatalog.js" as C
.import "../../services/state/ModuleStyle.js" as MS
// PillStyle — what the two module editors (Settings BAR › MODULES, the live editor) share: which style controls do
// something, which modules "one / this bar / everywhere" means, and the style those have in common.
// Pure functions on plain objects; callers pass clones and assign the result back.

var styleKeys = ["fill", "opacity", "border", "stepShape", "stepShow", "borderSize", "borderColor", "buttonStyle", "shapeOverride", "cornerRadius", "chamferSize", "chamferAngle", "skewAngle", "accent", "textColor", "density", "padX", "split", "attach"]
var MIXED = "mixed"                       // the modules differ: no choice lights up

function cornerModules(L) {
    var out = [], cs = L.corners || {}
    C.cornerIds.forEach(function (c) { (cs[c] || []).forEach(function (k) { out.push("corner." + c + "." + k) }) })
    return out
}
// The instance keys a change goes to. scope: "bar" (one bar, or "corner" for the four corners) | "every"
function targets(L, barId, scope) {
    L = L || {}
    if (scope !== "every") return barId === "corner" ? cornerModules(L) : MS.barModules(L, barId).map(function (m) { return m.mk })
    var out = []
    C.barIds.forEach(function (b) { out = out.concat(targets(L, b, "bar")) })
    return out.concat(cornerModules(L))
}
// The overrides all of them share; a choice they differ in is MIXED, a number they differ in is left out.
function common(overrides, keys) {
    var out = {}
    styleKeys.forEach(function (k) {
        var seen = keys.map(function (mk) { return ((overrides || {})[mk] || {})[k] })
        if (!seen.length || seen.every(function (v) { return v === undefined })) return
        if (seen.every(function (v) { return v === seen[0] })) out[k] = seen[0]
        else if (!seen.some(function (v) { return typeof v === "number" || typeof v === "boolean" })) out[k] = MIXED
    })
    return out
}
// Corners and notches have no island or edge of their own, a side bar no notch: drop what a module cannot use.
function patchFor(mk, patch) {
    var at = C.parseKey(mk) || {}, loose = at.corner || String(at.section).indexOf("notch") === 0, out = {}
    for (var k in patch) {
        if (loose && (k === "split" || k === "attach")) continue
        out[k] = k === "attach" && patch[k] === "notch" && C.isVerticalBar(at.barId) ? "flush" : patch[k]
    }
    return out
}
function clearPatch() { var p = {}; styleKeys.forEach(function (k) { p[k] = undefined }); return p }

// Which style controls do something for this module, so both editors hide the rest. `value(k)` is the resolved style.
function styleControls(barId, section, ov, value) {
    ov = ov || {}
    var corner = barId === "corner" || C.cornerIds.indexOf(section) >= 0, bay = String(section).indexOf("notch") === 0
    var split = !corner && !bay && (ov.split === true || Boolean(ov.attach && ov.attach !== "inherit"))
    var shape = ov.shapeOverride && ov.shapeOverride !== "inherit" ? ov.shapeOverride : ""
    var cut = !shape || shape === "chamfer"
    return {
        split: !corner && !bay,
        edges: corner || bay ? [] : C.moduleEdges.filter(function (e) { return e.v !== "notch" || !C.isVerticalBar(barId) }),
        looks: C.quickLooks.filter(function (q) { return q.patch.attach !== "notch" || (!corner && !bay && !C.isVerticalBar(barId)) }).map(function (q) {
            if (!corner && !bay) return q
            var p = {}
            for (var k in q.patch) if (k !== "split" && k !== "attach") p[k] = q.patch[k]
            return { t: q.t, hint: q.hint, patch: p }
        }),
        rounding: !shape, cut: cut,
        cutAngle: cut && (shape === "chamfer" || Number(value("chamferSize")) > 0),
        step: split && value("border") === "stepped",
        opacity: split || ov.opacity !== undefined || Boolean(ov.fill && ov.fill !== "none"),
        borderWidth: split || ov.borderSize !== undefined || Boolean(ov.border && ov.border !== "none")
    }
}

// Move one placed module (by its instance key) to another section of its bar, or to another corner; its style follows.
function movePlaced(L, mk, toSection) {
    var at = C.parseKey(mk)
    if (!at || at.section === toSection) return L
    if (at.corner) {
        if (C.cornerIds.indexOf(toSection) < 0) return L
        var cs = L.corners || (L.corners = {})
        cs[at.corner] = (cs[at.corner] || []).filter(function (k) { return k !== at.key })
        cs[toSection] = (cs[toSection] || []).filter(function (k) { return k !== at.key }).concat([at.key])
    } else {
        if (C.sectionsFor(at.barId).indexOf(toSection) < 0 || !L.bars[at.barId]) return L
        if (at.section.indexOf("notch") === 0) return C.removeFromBay(L, at.barId, at.key, toSection)
        var b = L.bars[at.barId]
        b[at.section] = (b[at.section] || []).filter(function (k) { return k !== at.key })
        b[toSection] = (b[toSection] || []).filter(function (k) { return k !== at.key }).concat([at.key])
    }
    C._renameOverride(L, mk, C.keyOf(at.barId || "", toSection, at.key))
    return L
}
