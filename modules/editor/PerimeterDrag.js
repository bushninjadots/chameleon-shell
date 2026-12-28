.pragma library
.import "../bar/ModuleCatalog.js" as Catalog
.import "./NotchSize.js" as NS

// PerimeterDrag — pure drop-zone hit-testing, edge/corner targeting, and direct-manipulation notch math
// across top, bottom, left, right rails and all 4 screen corners (TL/TR/BL/BR). Zero QML imports.
// What a finished edit writes into the layout is NotchEdit.js.

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

function _barList(barRects, outputName) {
    const out = [], prefix = outputName ? (outputName + ":") : ""
    const map = barRects || {}
    for (const k in map) {
        if (!Object.prototype.hasOwnProperty.call(map, k)) continue
        if (prefix && k.indexOf(prefix) !== 0 && k.indexOf(":") >= 0) continue
        if (map[k]) out.push(map[k])
    }
    return out
}

function notchScreenRect(barRect, notch, vertical) {
    if (!barRect || !notch) return null
    const span = vertical ? barRect.h : barRect.w
    const bw = barRect.bodyW || barRect.w || 34
    const bh = barRect.bodyH || barRect.h || 34
    const nW = Math.max(24, Number(notch.width) || 120)
    const nD = Math.max(8, Number(notch.depth) || 12)
    const pos = Number(notch.pos)
    const c = (pos > 1 ? pos : (Number.isFinite(pos) ? pos : 0.5) * span)
    const edge = barRect.edge || "top"
    if (edge === "top") {
        const y0 = (barRect.bodyY !== undefined ? barRect.bodyY : barRect.y) + bh - 2
        return { x: barRect.x + c - nW / 2, y: y0, w: nW, h: nD + 6, cx: barRect.x + c, edge: "top" }
    }
    if (edge === "bottom") {
        const y0 = (barRect.bodyY !== undefined ? barRect.bodyY : barRect.y) - nD - 4
        return { x: barRect.x + c - nW / 2, y: y0, w: nW, h: nD + 6, cx: barRect.x + c, edge: "bottom" }
    }
    if (edge === "left") {
        const x0 = (barRect.bodyX !== undefined ? barRect.bodyX : barRect.x) + bw - 2
        return { x: x0, y: barRect.y + c - nW / 2, w: nD + 6, h: nW, cy: barRect.y + c, edge: "left" }
    }
    const x0 = (barRect.bodyX !== undefined ? barRect.bodyX : barRect.x) - nD - 4
    return { x: x0, y: barRect.y + c - nW / 2, w: nD + 6, h: nW, cy: barRect.y + c, edge: "right" }
}

function hitTarget(x, y, sw, sh, barRects, outputName) {
    const w = Math.max(320, Number(sw) || 1920), h = Math.max(240, Number(sh) || 1080)
    const cw = 96, ch = 96
    const corners = [
        { id: "tl", label: "TOP-LEFT CORNER", x: 0, y: 0, w: cw, h: ch, px: 8, py: 8 },
        { id: "tr", label: "TOP-RIGHT CORNER", x: w - cw, y: 0, w: cw, h: ch, px: w - 82, py: 8 },
        { id: "bl", label: "BOTTOM-LEFT CORNER", x: 0, y: h - ch, w: cw, h: ch, px: 8, py: h - 62 },
        { id: "br", label: "BOTTOM-RIGHT CORNER", x: w - cw, y: h - ch, w: cw, h: ch, px: w - 82, py: h - 62 }
    ]
    for (let i = 0; i < corners.length; i++) {
        const c = corners[i]
        if (x >= c.x && x <= c.x + c.w && y >= c.y && y <= c.y + c.h) {
            return { kind: "corner", id: c.id, label: c.label,
                     previewRect: { x: c.px, y: c.py, w: 74, h: 54 } }
        }
    }

    const bars = _barList(barRects, outputName)
    for (let i = 0; i < bars.length; i++) {
        const br = bars[i], vert = br.edge === "left" || br.edge === "right"
        const ns = br.notches || []
        for (let b = 0; b < ns.length; b++) {
            const nr = notchScreenRect(br, ns[b], vert)
            if (nr && x >= nr.x - 10 && x <= nr.x + nr.w + 10 && y >= nr.y - 10 && y <= nr.y + nr.h + 10) {
                return { kind: "notch", barId: br.barId, bayIndex: b,
                         label: br.barId.toUpperCase() + " NOTCH #" + (b + 1),
                         previewRect: { x: nr.x, y: nr.y, w: nr.w, h: nr.h } }
            }
        }
    }

    const band = 110
    const dTop = y, dBot = h - y, dLeft = x, dRight = w - x
    let edge = ""
    if (dTop <= band && dTop <= dBot) edge = "top"
    else if (dBot <= band) edge = "bottom"
    else if (dLeft <= band && dLeft <= dRight) edge = "left"
    else if (dRight <= band) edge = "right"
    if (!edge) return null

    if (edge === "top" || edge === "bottom") {
        const sec = x < w * 0.33 ? "left" : x > w * 0.67 ? "right" : "center"
        const pw = Math.round(w * 0.24)
        const px = sec === "left" ? 16 : sec === "right" ? (w - pw - 16) : Math.round((w - pw) / 2)
        const py = edge === "top" ? 8 : (h - 42)
        return { kind: "bar", barId: edge, section: sec,
                 label: edge.toUpperCase() + " BAR · " + sec.toUpperCase(),
                 previewRect: { x: px, y: py, w: pw, h: 34 } }
    }
    const sec = y < h * 0.33 ? "top" : y > h * 0.67 ? "bottom" : "center"
    const ph = Math.round(h * 0.22)
    const py = sec === "top" ? 54 : sec === "bottom" ? (h - ph - 54) : Math.round((h - ph) / 2)
    const px = edge === "left" ? 8 : (w - 44)
    return { kind: "bar", barId: edge, section: sec,
             label: edge.toUpperCase() + " BAR · " + sec.toUpperCase(),
             previewRect: { x: px, y: py, w: 36, h: ph } }
}

function notchHandleUpdate(base, handle, dx, dy, barLen, edge, freeMove, safeMargin) {
    const lim = NS.limits(barLen, safeMargin), len = lim.len, margin = lim.margin
    const isVert = edge === "left" || edge === "right"
    const along = isVert ? dy : dx
    const outward = edge === "top" ? dy : edge === "bottom" ? -dy : edge === "left" ? dx : -dx
    const bPos = Number(base.pos)
    const bCx = (bPos > 1 ? bPos : (Number.isFinite(bPos) ? bPos : 0.5) * len)
    const maxW = lim.maxW
    const bW = clamp(Number(base.width) || 260, 80, maxW)
    const bD = clamp(Number(base.depth) || 16, 8, 96)
    const bS = clamp(Number(base.slope !== undefined ? base.slope : bD) || 0, 0, bW * 0.45)

    let cx = bCx, width = bW, depth = bD, slope = bS, snapped = false

    if (handle === "body") {
        cx = clamp(bCx + along, width / 2 + margin, len - width / 2 - margin)
        if (!freeMove) {
            const p = cx / len
            for (const snap of [0.25, 0.5, 0.75]) {
                if (Math.abs(p - snap) <= 0.015) { cx = snap * len; snapped = true; break }
            }
        }
    } else if ((handle === "start" || handle === "end") && !freeMove) {
        // a side pulled outward widens the notch on both sides: it stays centred where it is
        const grow = handle === "start" ? -along : along
        const room = 2 * Math.min(bCx - margin, len - margin - bCx)
        width = clamp(Math.round(bW + grow * 2), 80, Math.max(80, Math.min(maxW, room)))
    } else if (handle === "start") {          // Shift: only this side moves
        const rightEdge = bCx + bW / 2
        const newLeft = clamp(bCx - bW / 2 + along, margin, rightEdge - 80)
        width = clamp(Math.round(rightEdge - newLeft), 80, maxW)
        cx = rightEdge - width / 2
    } else if (handle === "end") {
        const leftEdge = bCx - bW / 2
        const newRight = clamp(bCx + bW / 2 + along, leftEdge + 80, len - margin)
        width = clamp(Math.round(newRight - leftEdge), 80, maxW)
        cx = leftEdge + width / 2
    } else if (handle === "depth") {
        depth = clamp(Math.round(bD + outward), 8, 96)
    } else if (handle === "slope") {
        slope = clamp(Math.round(bS + along), 0, Math.floor(width * 0.45))
    }

    slope = clamp(Math.round(slope), 0, Math.floor(width * 0.45))
    return Object.assign({}, base, {
        pos: Math.round((cx / len) * 10000) / 10000,
        width: Math.round(width),
        depth: Math.round(depth),
        slope: slope,
        snapped: snapped
    })
}

function detectNotchTransferEdge(sx, sy, sw, sh, currentEdge) {
    const w = Math.max(320, Number(sw) || 1920), h = Math.max(240, Number(sh) || 1080)
    const cur = currentEdge || "top"
    const hardEdge = 44, escapeAway = 96, softEdge = 88
    if (cur === "top" || cur === "bottom") {
        if (sx <= hardEdge) return "left"
        if (sx >= w - hardEdge) return "right"
        const away = cur === "top" ? sy : (h - sy)
        if (away > escapeAway) {
            if (cur !== "top" && sy <= softEdge) return "top"
            if (cur !== "bottom" && sy >= h - softEdge) return "bottom"
            if (sx <= softEdge) return "left"
            if (sx >= w - softEdge) return "right"
        }
        return cur
    }
    if (sy <= hardEdge) return "top"
    if (sy >= h - hardEdge) return "bottom"
    const away = cur === "left" ? sx : (w - sx)
    if (away > escapeAway) {
        if (sy <= softEdge) return "top"
        if (sy >= h - softEdge) return "bottom"
        if (cur !== "left" && sx <= softEdge) return "left"
        if (cur !== "right" && sx >= w - softEdge) return "right"
    }
    return cur
}

function transferPos(sx, sy, sw, sh, destEdge, freeMove) {
    const w = Math.max(320, Number(sw) || 1920), h = Math.max(240, Number(sh) || 1080)
    const vert = destEdge === "left" || destEdge === "right"
    let p = clamp(vert ? (sy / h) : (sx / w), 0.14, 0.86)
    if (!freeMove) {
        for (const s of [0.25, 0.5, 0.75]) {
            if (Math.abs(p - s) <= 0.025) { p = s; break }
        }
    }
    return Math.round(p * 10000) / 10000
}

// Three resize handles, always live in edit mode (no select-first): the two sides (drag outward = wider) and the far
// edge (drag away from the bar = deeper). hit: the whole side/edge is grabbable; pill: the visible grab bar.
function notchResizeHandles(it) {
    const nr = it.rect, vert = Boolean(it.vert), e = it.edge
    const len = vert ? nr.h : nr.w, deep = Math.max(4, (vert ? nr.w : nr.h) - 2.5)
    const s = Math.max(0, Math.min(len * 0.36, Number(it.notch && it.notch.slope) || 12))
    // along: position on the notch's length; out: distance from the bar's edge
    const at = (a, o) => e === "top" ? { x: nr.x + a, y: nr.y + 2 + o } : e === "bottom" ? { x: nr.x + a, y: nr.y + nr.h - 2 - o }
        : e === "left" ? { x: nr.x + 2 + o, y: nr.y + a } : { x: nr.x + nr.w - 2 - o, y: nr.y + a }
    const box = (a0, a1, o0, o1) => {
        const p = at(a0, o0), q = at(a1, o1)
        return { x: Math.round(Math.min(p.x, q.x)), y: Math.round(Math.min(p.y, q.y)), w: Math.round(Math.abs(q.x - p.x)), h: Math.round(Math.abs(q.y - p.y)) }
    }
    const pill = (a, o, along, out) => box(a - along / 2, a + along / 2, o - out / 2, o + out / 2)
    const sideOut = Math.max(18, deep * 0.7), mid = len / 2, bottomSpan = Math.max(40, len - s * 2 - 16)
    return [
        { h: "start", hit: box(-12, s + 10, -4, deep + 4), pill: pill(s / 2, deep / 2, 8, sideOut) },
        { h: "end",   hit: box(len - s - 10, len + 12, -4, deep + 4), pill: pill(len - s / 2, deep / 2, 8, sideOut) },
        { h: "depth", hit: box(mid - bottomSpan / 2, mid + bottomSpan / 2, deep - 10, deep + 14), pill: pill(mid, deep, 48, 8) }
    ]
}

function computeInsertIndex(slots, dragKey, dropCoord) {
    let idx = 0
    const list = slots || []
    for (let i = 0; i < list.length; i++) {
        const s = list[i]
        if (!s || !s.key || s.key === dragKey) continue
        if (s.mid < dropCoord) idx++
    }
    return idx
}

function collectNotchItems(rects, drag, outputName) {
    const out = [], rMap = rects || {}
    for (const k in rMap) {
        if (!Object.prototype.hasOwnProperty.call(rMap, k)) continue
        const br = rMap[k]
        if (!br || (outputName && k.indexOf(outputName + ":") !== 0 && k.indexOf(":") >= 0)) continue
        const vert = br.edge === "left" || br.edge === "right"
        const ns = br.notches || []
        for (let i = 0; i < ns.length; i++) {
            let n = ns[i]
            if (drag && drag.barId === br.barId && drag.index === i && drag.targetEdge === br.barId) n = drag
            const nr = notchScreenRect(br, n, vert)
            if (nr) out.push({ barId: br.barId, edge: br.edge, index: i, barLen: vert ? br.h : br.w, vert: vert, notch: n, rect: nr })
        }
    }
    return out
}

// The grip sits just outside the notch, past its depth: inside, it landed on the bar's own modules, which sit in
// a wide notch even when the bay docks none (the centre row is seated into it). 34 px out keeps its hit box clear of
// the depth handle's (which reaches 19 px past the notch).
function notchGripPoint(it) {
    const r = it.rect
    if (it.vert) {
        return { x: it.edge === "left" ? (r.x + r.w + 34) : (r.x - 34), y: r.y + r.h / 2 }
    }
    return { x: r.x + r.w / 2, y: it.edge === "bottom" ? (r.y - 34) : (r.y + r.h + 34) }
}

// the notch's outline in its rect's own coordinates, open on the bar side: [Qt.point-like {x, y}]
function notchOutline(it, w, h) {
    if (!it || !(w > 0) || !(h > 0)) return []
    const vert = Boolean(it.vert), len = vert ? h : w, deep = vert ? w : h
    const s = Math.max(0, Math.min(len * 0.36, Number(it.notch && it.notch.slope) || 12))
    const e = it.edge
    // along: position on the notch's length; out: distance from the bar (0 = the bar's edge, 2 px inside the rect)
    const pt = (along, out) => e === "top" ? { x: along, y: 2 + out } : e === "bottom" ? { x: along, y: h - 2 - out }
        : e === "left" ? { x: 2 + out, y: along } : { x: w - 2 - out, y: along }
    const d = Math.max(1, deep - 2.5)
    return [pt(0, 0), pt(s, d), pt(len - s, d), pt(len, 0)]
}

function formatNotchHud(d) {
    if (!d) return ""
    if (d.targetEdge !== d.barId) return "MOVE NOTCH → " + String(d.targetEdge || "").toUpperCase()
    return "W " + d.width + " · D " + d.depth + " · S " + d.slope + " · " + Math.round((d.pos || 0.5) * 100) + "%" + (d.snapped ? " [SNAP]" : "")
}

function makeNotchDrag(it, handleName, screenPt) {
    const n = it.notch || {}
    const depth = Number(n.depth) || Catalog.newNotch.depth
    return {
        barId: it.barId, index: it.index, edge: it.edge, barLen: it.barLen, targetEdge: it.barId,
        handle: handleName, startPt: { x: screenPt.x, y: screenPt.y },
        base: Object.assign({}, n),
        pos: Number(n.pos) || Catalog.newNotch.pos, width: Number(n.width) || Catalog.newNotch.width,
        depth: depth, slope: Number(n.slope !== undefined ? n.slope : depth) || depth,
        radius: Number(n.radius) || Catalog.newNotch.radius, curve: n.curve || "", snapped: false
    }
}

function handleCursorKind(handleName, vert) {
    if (handleName === "depth") return vert ? "h" : "v"
    if (handleName === "start" || handleName === "end" || handleName === "slope") return vert ? "v" : "h"
    return "all"
}

function buildEditMaskRects(notchItems, selectedNotch, gripPointFn) {
    const grips = [], bays = [], hnds = []
    const list = notchItems || []
    const gpFn = gripPointFn || notchGripPoint
    for (let i = 0; i < list.length && grips.length < 6; i++) {
        const it = list[i], gp = gpFn(it)
        const gw = it.vert ? 14 : 62, gh = it.vert ? 54 : 14
        grips.push({ x: Math.round(gp.x - gw / 2 - 6), y: Math.round(gp.y - gh / 2 - 6), w: gw + 12, h: gh + 12 })
        if (!(it.notch && Array.isArray(it.notch.modules) && it.notch.modules.length > 0)) {
            bays.push({ x: Math.round(it.rect.x - 2), y: Math.round(it.rect.y - 2), w: Math.round(it.rect.w + 4), h: Math.round(it.rect.h + 4) })
        }
        const pts = notchResizeHandles(it)
        for (let j = 0; j < pts.length; j++) hnds.push(pts[j].hit)
    }
    return { grips: grips, bays: bays, hnds: hnds, all: grips.concat(bays, hnds) }
}
