.pragma library

// BarPopoutMath — pure geometry, timing, and hover-intent math for BarPopoutStage (chameleon-x3l).
// Adapted from quickshell-dots Popouts.qml + Bar.qml, generalized for top + bottom Chameleon bars.

function revealDuration(open, panelHeight, speed, reducedMotion) {
    if (reducedMotion || !(speed > 0)) return 0
    const h = Math.max(0, Number(panelHeight) || 0)
    const base = open ? (240 + 0.45 * h) : (230 + 0.4 * h)
    return Math.round(base * speed)
}

function clampedCenterX(drawnCenter, panelW, rootW, flare, pad, hostX1, hostX2, continuous) {
    const p = pad === undefined ? 6 : pad
    const cont = continuous !== false
    const f = cont ? Math.max(0, Number(flare) || 0) : 0
    const w = Math.max(0, Number(panelW) || 0)
    const rw = Math.max(0, Number(rootW) || 0)
    const lo = f + p
    const hi = Math.max(lo, rw - w - f - p)
    let x = Math.max(lo, Math.min(hi, (Number(drawnCenter) || 0) - w / 2))
    if (!cont) {
        const hx1 = Number(hostX1), hx2 = Number(hostX2)
        if (isFinite(hx1) && Math.abs(x - hx1) <= 28 && hx1 >= lo && hx1 <= hi) x = hx1
        else if (isFinite(hx2) && Math.abs((x + w) - hx2) <= 28 && (hx2 - w) >= lo && (hx2 - w) <= hi) x = hx2 - w
    }
    return Math.round(x)
}

function flareRadius(flare, panelY, panelH, corner, edgeY, isBottom) {
    const f = Math.max(0, Number(flare) || 0)
    const y = Number(panelY) || 0
    const h = Math.max(0, Number(panelH) || 0)
    const c = Math.max(0, Number(corner) || 0)
    const ey = Number(edgeY) || 0
    const span = isBottom ? (ey - (y + c)) : (y + h - c - ey)
    return Math.max(0, Math.min(f, span))
}

function sideFlares(flare, panelX, panelW, hostX1, hostX2, continuous, maxR) {
    const r = Math.min(Math.max(0, Number(flare) || 0), Math.max(0, Number(maxR) || 0))
    if (r <= 0) return { left: 0, right: 0 }
    if (continuous) return { left: r, right: r }
    const x0 = Number(panelX) || 0
    const x1 = x0 + (Number(panelW) || 0)
    const hx1 = Number(hostX1)
    const hx2 = Number(hostX2)
    // Floating islands only flare along edges where the host island extends past the panel shoulder
    const leftFit = isFinite(hx1) ? Math.max(0, x0 - hx1) : r
    const rightFit = isFinite(hx2) ? Math.max(0, hx2 - x1) : r
    return { left: Math.min(r, leftFit), right: Math.min(r, rightFit) }
}

function _f(v) { return Number(v).toFixed(2) }

function _cornerSeg(r, ch, cpx, cpy, tx, ty, sweep) {
    if (ch > 0.5) return " L" + _f(tx) + "," + _f(ty)
    if (r > 0.5) return " A" + _f(r) + "," + _f(r) + " 0 0 " + sweep + " " + _f(tx) + "," + _f(ty)
    return ""
}

function _flareSeg(r, ch, tx, ty, sweep) {
    if (!(r > 0.5)) return ""
    if (ch > 0.5) return " L" + _f(tx) + "," + _f(ty)
    return " A" + _f(r) + "," + _f(r) + " 0 0 " + sweep + " " + _f(tx) + "," + _f(ty)
}

function panelSvg(panelX, panelY, panelW, panelH, barEdge, overlap, rL, rR, corner, isBottom, hostX1, hostX2, continuous, chamfer) {
    if (!(panelW > 0 && panelH > 0)) return { fill: "", stroke: "" }
    const x0 = panelX, x1 = panelX + panelW
    const ch = Math.max(0, Number(chamfer) || 0)
    const rad = ch > 0 ? 0 : Math.max(0, Number(corner) || 0)
    const c = Math.max(0, Math.min(ch > 0 ? ch : rad, panelW / 2, panelH / 2))
    const cont = continuous !== false
    const hx1 = Number(hostX1), hx2 = Number(hostX2)
    const overL = !cont && isFinite(hx1) && x0 < hx1 - 0.5
    const overR = !cont && isFinite(hx2) && x1 > hx2 + 0.5
    if (overL || overR) return _islandSvg(x0, x1, panelY, panelW, panelH, barEdge, overlap, rL, rR, rad, ch, isBottom, hx1, hx2, overL, overR)

    if (!isBottom) {
        const botY = panelY + panelH
        const underY = Math.min(panelY, barEdge) - overlap
        const arch = "M" + _f(x0 - rL) + "," + _f(barEdge)
            + _flareSeg(rL, ch, x0, barEdge + rL, 1)
            + " L" + _f(x0) + "," + _f(botY - c)
            + _cornerSeg(c, ch, x0, botY, x0 + c, botY, 0)
            + " L" + _f(x1 - c) + "," + _f(botY)
            + _cornerSeg(c, ch, x1, botY, x1, botY - c, 0)
            + " L" + _f(x1) + "," + _f(barEdge + rR)
            + _flareSeg(rR, ch, x1 + rR, barEdge, 1)
        const fill = "M" + _f(x0 - rL) + "," + _f(underY) + " L" + arch.slice(1) + " L" + _f(x1 + rR) + "," + _f(underY) + " Z"
        return { fill: fill, stroke: arch }
    }
    const topY = panelY
    const underY = Math.max(panelY + panelH, barEdge) + overlap
    const arch = "M" + _f(x0 - rL) + "," + _f(barEdge)
        + _flareSeg(rL, ch, x0, barEdge - rL, 0)
        + " L" + _f(x0) + "," + _f(topY + c)
        + _cornerSeg(c, ch, x0, topY, x0 + c, topY, 1)
        + " L" + _f(x1 - c) + "," + _f(topY)
        + _cornerSeg(c, ch, x1, topY, x1, topY + c, 1)
        + " L" + _f(x1) + "," + _f(barEdge - rR)
        + _flareSeg(rR, ch, x1 + rR, barEdge, 0)
    const fill = "M" + _f(x0 - rL) + "," + _f(underY) + " L" + arch.slice(1) + " L" + _f(x1 + rR) + "," + _f(underY) + " Z"
    return { fill: fill, stroke: arch }
}

function _islandSvg(x0, x1, panelY, panelW, panelH, barEdge, overlap, rL, rR, rad, ch, isBottom, hx1, hx2, overL, overR) {
    const exposedH = isBottom ? Math.max(0, barEdge - panelY) : Math.max(0, (panelY + panelH) - barEdge)
    if (exposedH <= 0.5) return { fill: "", stroke: "" }
    const joinL = Math.max(x0, Math.min(x1, hx1))
    const joinR = Math.max(joinL, Math.min(x1, hx2))
    const hasJoin = (joinR - joinL) > 1
    const baseC = ch > 0 ? ch : rad
    const outerC = Math.max(0, Math.min(baseC, panelW / 2, exposedH / 2))
    const tlW = overL ? Math.max(0, joinL - x0) : 0
    const trW = overR ? Math.max(0, x1 - joinR) : 0
    const tlC = overL ? Math.max(0, Math.min(baseC, tlW, exposedH / 2)) : 0
    const trC = overR ? Math.max(0, Math.min(baseC, trW, exposedH / 2)) : 0
    const flushL = !overL && Math.abs(x0 - hx1) <= 0.5
    const flushR = !overR && Math.abs(x1 - hx2) <= 0.5
    const tuckL = flushL && rad > 0 ? Math.min(overlap, rad) : 0
    const tuckR = flushR && rad > 0 ? Math.min(overlap, rad) : 0
    const edgeY = isBottom ? barEdge + 0.5 : barEdge - 0.5
    const underY = isBottom ? barEdge + overlap : barEdge - overlap

    if (!hasJoin) {
        const yT = isBottom ? panelY : edgeY
        const yB = isBottom ? edgeY : panelY + panelH
        const box = "M" + _f(x0 + outerC) + "," + _f(yT) + " L" + _f(x1 - outerC) + "," + _f(yT)
            + _cornerSeg(outerC, ch, x1, yT, x1, yT + outerC, 1) + " L" + _f(x1) + "," + _f(yB - outerC)
            + _cornerSeg(outerC, ch, x1, yB, x1 - outerC, yB, 1) + " L" + _f(x0 + outerC) + "," + _f(yB)
            + _cornerSeg(outerC, ch, x0, yB, x0, yB - outerC, 1) + " L" + _f(x0) + "," + _f(yT + outerC)
            + _cornerSeg(outerC, ch, x0, yT, x0 + outerC, yT, 1) + " Z"
        return { fill: box, stroke: box }
    }

    if (!isBottom) {
        const botY = panelY + panelH
        const startX = overL ? joinL : (x0 - rL)
        const startY = overL ? edgeY : (barEdge - tuckL)
        const endX = overR ? joinR : (x1 + rR)
        const endY = overR ? edgeY : (barEdge - tuckR)
        let arch = "M" + _f(startX) + "," + _f(startY)
        if (overL) {
            arch += " L" + _f(x0 + tlC) + "," + _f(edgeY) + _cornerSeg(tlC, ch, x0, edgeY, x0, edgeY + tlC, 0)
        } else if (rL > 0.5) {
            arch += _flareSeg(rL, ch, x0, barEdge + rL, 1)
        }
        arch += " L" + _f(x0) + "," + _f(botY - outerC)
            + _cornerSeg(outerC, ch, x0, botY, x0 + outerC, botY, 0)
            + " L" + _f(x1 - outerC) + "," + _f(botY)
            + _cornerSeg(outerC, ch, x1, botY, x1, botY - outerC, 0)
        if (overR) {
            arch += " L" + _f(x1) + "," + _f(edgeY + trC) + _cornerSeg(trC, ch, x1, edgeY, x1 - trC, edgeY, 0)
                + " L" + _f(joinR) + "," + _f(edgeY)
        } else {
            arch += " L" + _f(x1) + "," + _f(barEdge + rR) + _flareSeg(rR, ch, x1 + rR, barEdge, 1)
            if (tuckR > 0) arch += " L" + _f(endX) + "," + _f(endY)
        }
        const fill = "M" + _f(startX) + "," + _f(underY) + " L" + arch.slice(1) + " L" + _f(endX) + "," + _f(underY) + " Z"
        return { fill: fill, stroke: arch }
    }

    const topY = panelY
    const startX = overL ? joinL : (x0 - rL)
    const startY = overL ? edgeY : (barEdge + tuckL)
    const endX = overR ? joinR : (x1 + rR)
    const endY = overR ? edgeY : (barEdge + tuckR)
    let arch = "M" + _f(startX) + "," + _f(startY)
    if (overL) {
        arch += " L" + _f(x0 + tlC) + "," + _f(edgeY) + _cornerSeg(tlC, ch, x0, edgeY, x0, edgeY - tlC, 1)
    } else if (rL > 0.5) {
        arch += _flareSeg(rL, ch, x0, barEdge - rL, 0)
    }
    arch += " L" + _f(x0) + "," + _f(topY + outerC)
        + _cornerSeg(outerC, ch, x0, topY, x0 + outerC, topY, 1)
        + " L" + _f(x1 - outerC) + "," + _f(topY)
        + _cornerSeg(outerC, ch, x1, topY, x1, topY + outerC, 1)
    if (overR) {
        arch += " L" + _f(x1) + "," + _f(edgeY - trC) + _cornerSeg(trC, ch, x1, edgeY, x1 - trC, edgeY, 1)
            + " L" + _f(joinR) + "," + _f(edgeY)
    } else {
        arch += " L" + _f(x1) + "," + _f(barEdge - rR) + _flareSeg(rR, ch, x1 + rR, barEdge, 0)
        if (tuckR > 0) arch += " L" + _f(endX) + "," + _f(endY)
    }
    const fill = "M" + _f(startX) + "," + _f(underY) + " L" + arch.slice(1) + " L" + _f(endX) + "," + _f(underY) + " Z"
    return { fill: fill, stroke: arch }
}

function isFarSwitch(open, pinned, sameName, itemCenterX, currentCenterX, rootW) {
    if (!open || pinned || sameName) return false
    const mid = (Number(rootW) || 0) / 2
    return ((Number(itemCenterX) || 0) < mid) !== ((Number(currentCenterX) || 0) < mid)
}

function withinTrigger(itemLeft, itemWidth, pointerX, pad) {
    const p = pad === undefined ? 4 : pad
    const w = Number(itemWidth) || 0
    if (w <= 0) return false
    const left = (Number(itemLeft) || 0) - p
    return pointerX >= left && pointerX <= left + w + p * 2
}

function withinTriggerRect(itemX, itemY, itemW, itemH, px, py, pad) {
    if (!withinTrigger(itemX, itemW, px, pad)) return false
    const h = Number(itemH) || 0
    if (h <= 0 || py === undefined || !isFinite(py)) return true
    const yPad = pad === undefined ? 6 : pad + 2
    const top = (Number(itemY) || 0) - yPad
    return py >= top && py <= top + h + yPad * 2
}

function closeDelayMs(name) {
    return name === "player" ? 700 : 280
}

function shouldQueueShow(open, reveal, targetX, drawnCenter) {
    return !open && (Number(reveal) || 0) > 0 && Math.abs((Number(targetX) || 0) - (Number(drawnCenter) || 0)) > 40
}

function revealOpacity(p, style, reducedMotion) {
    if (reducedMotion || !style || style === "slide") return 1
    return Math.max(0, Math.min(1, (Number(p) || 0) * 1.4))
}

function revealScale(p, style, reducedMotion) {
    if (reducedMotion) return 1
    const v = Number(p) || 0
    if (style === "pop") return 0.6 + 0.4 * v
    if (style === "zoom") return 1.1 - 0.1 * Math.min(1, v)
    return 1
}
