.pragma library

// BarPopoutMath — pure geometry, timing, and hover-intent math for BarPopoutStage (chameleon-x3l).
// Adapted from quickshell-dots Popouts.qml + Bar.qml, generalized for top + bottom Chameleon bars.

function revealDuration(open, panelHeight, speed, reducedMotion) {
    if (reducedMotion || !(speed > 0)) return 0
    const h = Math.max(0, Number(panelHeight) || 0)
    const base = open ? (240 + 0.45 * h) : (230 + 0.4 * h)
    return Math.round(base * speed)
}

function clampedCenterX(drawnCenter, panelW, rootW, flare, pad) {
    const p = pad === undefined ? 6 : pad
    const f = Math.max(0, Number(flare) || 0)
    const w = Math.max(0, Number(panelW) || 0)
    const rw = Math.max(0, Number(rootW) || 0)
    const lo = f + p
    const hi = Math.max(lo, rw - w - f - p)
    return Math.round(Math.max(lo, Math.min(hi, (Number(drawnCenter) || 0) - w / 2)))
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

function panelSvg(panelX, panelY, panelW, panelH, barEdge, overlap, rL, rR, corner, isBottom) {
    if (!(panelW > 0 && panelH > 0)) return { fill: "", stroke: "" }
    const x0 = panelX, x1 = panelX + panelW
    const c = Math.max(0, Math.min(corner, panelW / 2, panelH / 2))
    const f = v => Number(v).toFixed(2)
    if (!isBottom) {
        const botY = panelY + panelH
        const underY = Math.min(panelY, barEdge) - overlap
        const arch = "M" + f(x0 - rL) + "," + f(barEdge)
            + (rL > 0.5 ? " A" + f(rL) + "," + f(rL) + " 0 0 1 " + f(x0) + "," + f(barEdge + rL) : "")
            + " L" + f(x0) + "," + f(botY - c)
            + (c > 0.5 ? " A" + f(c) + "," + f(c) + " 0 0 0 " + f(x0 + c) + "," + f(botY) : "")
            + " L" + f(x1 - c) + "," + f(botY)
            + (c > 0.5 ? " A" + f(c) + "," + f(c) + " 0 0 0 " + f(x1) + "," + f(botY - c) : "")
            + " L" + f(x1) + "," + f(barEdge + rR)
            + (rR > 0.5 ? " A" + f(rR) + "," + f(rR) + " 0 0 1 " + f(x1 + rR) + "," + f(barEdge) : "")
        const fill = "M" + f(x0 - rL) + "," + f(underY) + " L" + f(x0 - rL) + "," + f(barEdge)
            + arch.slice(1) + " L" + f(x1 + rR) + "," + f(underY) + " Z"
        return { fill: fill, stroke: arch }
    }
    const topY = panelY
    const underY = Math.max(panelY + panelH, barEdge) + overlap
    const arch = "M" + f(x0 - rL) + "," + f(barEdge)
        + (rL > 0.5 ? " A" + f(rL) + "," + f(rL) + " 0 0 0 " + f(x0) + "," + f(barEdge - rL) : "")
        + " L" + f(x0) + "," + f(topY + c)
        + (c > 0.5 ? " A" + f(c) + "," + f(c) + " 0 0 1 " + f(x0 + c) + "," + f(topY) : "")
        + " L" + f(x1 - c) + "," + f(topY)
        + (c > 0.5 ? " A" + f(c) + "," + f(c) + " 0 0 1 " + f(x1) + "," + f(topY + c) : "")
        + " L" + f(x1) + "," + f(barEdge - rR)
        + (rR > 0.5 ? " A" + f(rR) + "," + f(rR) + " 0 0 0 " + f(x1 + rR) + "," + f(barEdge) : "")
    const fill = "M" + f(x0 - rL) + "," + f(underY) + " L" + f(x0 - rL) + "," + f(barEdge)
        + arch.slice(1) + " L" + f(x1 + rR) + "," + f(underY) + " Z"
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
