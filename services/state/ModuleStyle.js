.pragma library
// ModuleStyle — how a bar module's look resolves, and the bulk edits SYS.CFG's Module style card makes.
// Tiers, nearest first (ShellState.resolve / sourceOf):
//   module  layout.moduleOverrides["<bar>.<section>.<key>"]
//   section geometry.bars.<bar>.sections.<section>      (left | center | right, top | bottom on side bars, notch<i>)
//   bar     geometry.bars.<bar>
//   global  geometry.global
// A scope is { kind: "all" } | { kind: "bar", barId } | { kind: "section", barId, section } | { kind: "selected", modules: [mk] }.
// "Apply" writes the scope's own tier (global, a bar, a section; selected modules get module values). What still
// wins below that tier inside the scope is an override: overrides() lists it, clearOverrides() removes it.
// Pure functions on plain objects; callers pass clones (ShellState.clone) and assign the result back.

var keys = ["fill", "border", "stepShape", "stepShow", "borderSize", "borderColor", "cornerRadius", "chamferSize", "buttonStyle"]
var tiers = ["module", "section", "bar", "global"]
var horizontal = ["left", "center", "right"], vertical = ["top", "center", "bottom"], barIds = ["top", "bottom", "left", "right"]
var cornerIds = ["tl", "tr", "bl", "br"]

function barOf(barId) { return barId === "corner" ? "top" : String(barId || "top") }
// "top.left.net" -> "left"; corners ("corner.tl.net") and bare keys have no section
function sectionOf(mk) {
    var p = String(mk || "").split(".")
    return p.length >= 3 && p[0] !== "corner" ? p[1] : ""
}
function barProfile(G, barId) { return ((G && G.bars) || {})[barOf(barId)] || {} }
function sectionProfile(G, barId, section) { return section ? (barProfile(G, barId).sections || {})[section] || null : null }

// the value a module draws with and the tier it came from: { value, source }
function lookup(G, L, barId, mk, key) {
    var mo = mk ? ((L && L.moduleOverrides) || {})[mk] : null
    if (mo && mo[key] !== undefined) return { value: mo[key], source: "module" }
    var bp = barProfile(G, barId)
    var sp = bp.sections && mk ? bp.sections[sectionOf(mk)] : null   // most bars have no section tier: skip the split
    if (sp && sp[key] !== undefined) return { value: sp[key], source: "section" }
    if (bp[key] !== undefined) return { value: bp[key], source: "bar" }
    return { value: ((G && G.global) || {})[key], source: "global" }
}
function value(G, L, barId, mk, key) { return lookup(G, L, barId, mk, key).value }
function source(G, L, barId, mk, key) { return lookup(G, L, barId, mk, key).source }

function sectionsOf(barId) { return barId === "left" || barId === "right" ? vertical : horizontal }
// every placed module of one bar: [{ mk, barId, section, key }] (sections, then notch bays)
function barModules(L, barId) {
    var b = ((L && L.bars) || {})[barId], out = []
    if (!b) return out
    var secs = sectionsOf(barId)
    for (var i = 0; i < secs.length; i++)
        (b[secs[i]] || []).forEach(function (k) { out.push({ mk: barId + "." + secs[i] + "." + k, barId: barId, section: secs[i], key: k }) })
    ;(b.notches || []).forEach(function (n, j) {
        (n.modules || []).forEach(function (k) { out.push({ mk: barId + ".notch" + j + "." + k, barId: barId, section: "notch" + j, key: k }) })
    })
    return out
}
function modulesIn(L, scope) {
    scope = scope || { kind: "all" }
    if (scope.kind === "selected") {
        var want = scope.modules || []
        return want.map(function (mk) { var p = String(mk).split("."); return { mk: mk, barId: p[0] === "corner" ? "corner" : p[0], section: sectionOf(mk), key: p[2] || "" } })
    }
    if (scope.kind === "bar") return barModules(L, scope.barId)
    if (scope.kind === "section") return barModules(L, scope.barId).filter(function (m) { return m.section === scope.section })
    var out = []
    for (var i = 0; i < barIds.length; i++) out = out.concat(barModules(L, barIds[i]))
    var cs = (L && L.corners) || {}
    cornerIds.forEach(function (c) { (cs[c] || []).forEach(function (k) { out.push({ mk: "corner." + c + "." + k, barId: "corner", section: "", key: k }) }) })
    return out
}

function ensure(o, k) { if (!o[k] || typeof o[k] !== "object" || Array.isArray(o[k])) o[k] = {}; return o[k] }
function put(target, patch) {
    var changed = false
    for (var k in patch) {
        if (!Object.prototype.hasOwnProperty.call(patch, k) || keys.indexOf(k) < 0) continue
        var v = patch[k]
        if (v === undefined || v === null) { if (target[k] !== undefined) { delete target[k]; changed = true } }
        else if (target[k] !== v) { target[k] = v; changed = true }
    }
    return changed
}
function prune(G, barId, section) {
    var bp = ((G.bars || {})[barId]) || null
    if (!bp || !bp.sections) return
    if (section && bp.sections[section] && Object.keys(bp.sections[section]).length === 0) delete bp.sections[section]
    if (Object.keys(bp.sections).length === 0) delete bp.sections
}
function pruneModule(L, mk) { var mo = L.moduleOverrides || {}; if (mo[mk] && Object.keys(mo[mk]).length === 0) delete mo[mk] }

// write patch ({ border: "glow", borderSize: 2 }; undefined deletes) to the scope's own tier.
// Returns { geometry: bool, layout: bool }: which domains changed.
function apply(G, L, scope, patch) {
    var res = { geometry: false, layout: false }
    scope = scope || { kind: "all" }
    if (scope.kind === "selected") {
        var mo = ensure(L, "moduleOverrides")
        modulesIn(L, scope).forEach(function (m) {
            var o = mo[m.mk] || {}
            if (put(o, patch)) { mo[m.mk] = o; res.layout = true }
            pruneModule(L, m.mk)
        })
        return res
    }
    if (scope.kind === "all") { res.geometry = put(ensure(G, "global"), patch); return res }
    var bars = ensure(G, "bars"), bp = ensure(bars, scope.barId)
    if (scope.kind === "bar") { res.geometry = put(bp, patch); return res }
    res.geometry = put(ensure(ensure(bp, "sections"), scope.section), patch)
    prune(G, scope.barId, scope.section)
    return res
}

function pick(o, ks) { var hit = []; if (o) ks.forEach(function (k) { if (o[k] !== undefined) hit.push(k) }); return hit }
// what still wins below the scope's tier for these keys:
// { modules: [{ mk, keys }], tiers: [{ tier: "bar"|"section", barId, section, keys }], count }
function overrides(G, L, scope, ks) {
    ks = ks || keys
    scope = scope || { kind: "all" }
    var out = { modules: [], tiers: [], count: 0 }
    var mo = (L && L.moduleOverrides) || {}   // picked modules too: their own values are overrides of the shared style
    modulesIn(L, scope).forEach(function (m) { var hit = pick(mo[m.mk], ks); if (hit.length) out.modules.push({ mk: m.mk, keys: hit }) })
    var bids = scope.kind === "all" ? barIds : scope.kind === "bar" ? [scope.barId] : []
    bids.forEach(function (bid) {
        var bp = barProfile(G, bid)
        if (scope.kind === "all") { var hb = pick(bp, ks); if (hb.length) out.tiers.push({ tier: "bar", barId: bid, section: "", keys: hb }) }
        var secs = bp.sections || {}
        Object.keys(secs).forEach(function (s) { var hs = pick(secs[s], ks); if (hs.length) out.tiers.push({ tier: "section", barId: bid, section: s, keys: hs }) })
    })
    out.count = out.modules.length + out.tiers.length
    return out
}

// remove every override overrides() reports, so the whole scope follows its shared tier again
function clearOverrides(G, L, scope, ks) {
    ks = ks || keys
    var found = overrides(G, L, scope, ks), res = { geometry: false, layout: false }
    var unset = {}
    ks.forEach(function (k) { unset[k] = undefined })
    found.modules.forEach(function (m) {
        var o = L.moduleOverrides[m.mk]
        if (put(o, unset)) res.layout = true
        pruneModule(L, m.mk)
    })
    found.tiers.forEach(function (t) {
        var bp = G.bars[t.barId]
        var target = t.tier === "bar" ? bp : bp.sections[t.section]
        if (put(target, unset)) res.geometry = true
        if (t.tier === "section") prune(G, t.barId, t.section)
    })
    return res
}

// one module back to the shared style: drop its style keys, keep placement and options (split, attach, apps…)
function resetModule(L, mk, ks) {
    var o = ((L && L.moduleOverrides) || {})[mk]
    if (!o) return false
    var unset = {}
    ;(ks || keys).forEach(function (k) { unset[k] = undefined })
    var changed = put(o, unset)
    pruneModule(L, mk)
    return changed
}
function styleKeysOf(L, mk) { return pick(((L && L.moduleOverrides) || {})[mk], keys) }
