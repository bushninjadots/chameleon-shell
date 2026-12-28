.pragma library
.import "../bar/ModuleCatalog.js" as Catalog

// NotchEdit — what editing a notch writes into the layout: change it, move it to another bar, add one, delete one.
// Pure functions on a layout object; the pointer math is PerimeterDrag.js, the size limits NotchSize.js.

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

function canonicalNotchEdge(barId) {
    return barId === "bottom" ? "top" : barId === "left" ? "right" : barId === "right" ? "left" : "bottom"
}

function _ensureBar(L, barId) {
    const bars = L.bars || (L.bars = {})
    if (!bars[barId]) {
        const vert = barId === "left" || barId === "right"
        bars[barId] = vert
            ? { enabled: true, edge: barId, shape: "notch", attach: "floating", width: 38, gapsOut: 6, islandGap: 8, exclusiveZone: true, notches: [], top: [], center: [], bottom: [] }
            : { enabled: true, edge: barId, mode: barId === "bottom" ? "notched" : "normal", shape: "notch", attach: "floating", height: 32, gapsOut: 6, islandGap: 8, exclusiveZone: true, notches: [], left: [], center: [], right: [] }
    }
    return bars[barId]
}

function applyNotchEdit(L, fromBarId, index, patch, toBarId) {
    const bars = L.bars || (L.bars = {})
    const src = bars[fromBarId]
    if (!src || !Array.isArray(src.notches) || index < 0 || index >= src.notches.length)
        return { layout: L, barId: fromBarId, index: index }
    const destId = toBarId && toBarId !== fromBarId ? toBarId : fromBarId
    const nextN = Object.assign({}, src.notches[index], {
        pos: Number(patch.pos), width: Math.round(Number(patch.width)),
        depth: Math.round(Number(patch.depth)), slope: Math.round(Number(patch.slope)),
        radius: Math.round(Number(patch.radius) || 0), curve: patch.curve || ""
    })
    for (const k of ["behavior", "trigger", "events", "extendDepth", "extendWidth", "modules"]) {
        if (patch[k] !== undefined) nextN[k] = patch[k]
    }
    delete nextN.snapped
    if (destId === fromBarId) {
        src.notches = src.notches.map((n, i) => i === index ? nextN : n)
        return { layout: L, barId: fromBarId, index: index }
    }
    const removed = src.notches.slice()
    removed.splice(index, 1)
    src.notches = removed
    const dst = _ensureBar(L, destId)
    dst.enabled = true
    dst.shape = "notch"
    if (destId === "bottom") dst.mode = "notched"
    nextN.pos = (patch.transferPos !== undefined && Number.isFinite(Number(patch.transferPos))) ? Number(patch.transferPos) : 0.5
    nextN.width = Math.round(clamp(nextN.width, 100, (destId === "left" || destId === "right") ? 340 : 600))
    nextN.slope = Math.round(clamp(nextN.slope, 0, Math.floor(nextN.width * 0.45)))
    nextN.edge = canonicalNotchEdge(destId)
    const dstNotches = Array.isArray(dst.notches) ? dst.notches.slice() : []
    dstNotches.push(nextN)
    dst.notches = dstNotches
    return { layout: L, barId: destId, index: dstNotches.length - 1 }
}

function addNotchToBar(L, barId) {
    const bid = barId || "top"
    const b = _ensureBar(L, bid)
    b.enabled = true
    b.shape = "notch"
    if (bid === "bottom") b.mode = "notched"
    const list = Array.isArray(b.notches) ? b.notches.slice() : []
    const positions = [0.5, 0.25, 0.75, 0.35, 0.65]
    let pos = 0.5
    for (let i = 0; i < positions.length; i++) {
        if (!list.some(n => Math.abs((Number(n.pos) || 0.5) - positions[i]) < 0.08)) { pos = positions[i]; break }
    }
    list.push(Object.assign({ curve: "" }, Catalog.newNotch, { edge: canonicalNotchEdge(bid), pos: pos }))
    b.notches = list
    return { layout: L, barId: bid, index: list.length - 1 }
}

// modules docked in the deleted bay go back to the bar's centre section instead of vanishing from the layout. Their
// per-module overrides (<bar>.notch<i>.<key>) follow them to <bar>.center.<key>, and the later bays' overrides shift
// down with their bays (notch<j> → notch<j-1>), so a style set on bay 3 stays on that bay once bay 2 is gone.
function deleteNotchFromBar(L, barId, index) {
    const b = (L.bars || {})[barId]
    if (!b || !Array.isArray(b.notches) || index < 0 || index >= b.notches.length) return L
    const docked = Array.isArray(b.notches[index].modules) ? b.notches[index].modules : []
    if (docked.length) b.center = (Array.isArray(b.center) ? b.center : []).concat(docked.filter(k => (b.center || []).indexOf(k) < 0))
    const next = b.notches.slice()
    next.splice(index, 1)
    b.notches = next
    shiftNotchOverrides(L, barId, index)
    return L
}
function shiftNotchOverrides(L, barId, index) {
    const ov = L.moduleOverrides
    if (!ov || typeof ov !== "object") return
    const pre = barId + ".notch", moved = {}
    Object.keys(ov).forEach(mk => {
        if (mk.indexOf(pre) !== 0) return
        const rest = mk.slice(pre.length), dot = rest.indexOf(".")
        const j = dot > 0 ? Number(rest.slice(0, dot)) : NaN, key = dot > 0 ? rest.slice(dot + 1) : ""
        if (!Number.isInteger(j) || j < index || !key) return
        const to = j === index ? barId + ".center." + key : pre + (j - 1) + "." + key
        // a module already in the centre keeps the centre's own override
        if (!(j === index && ov[to] !== undefined)) moved[to] = ov[mk]
        delete ov[mk]
    })
    Object.keys(moved).forEach(k => { ov[k] = moved[k] })
}
