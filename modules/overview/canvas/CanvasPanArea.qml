pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// CanvasPanArea — background pan (with inertia) and wheel zoom behind the overview's cards and HUD; a plain click closes.
// Extracted from CanvasOverview (ceiling trim); ov is the CanvasOverview root.
MouseArea {
    id: panMa
    required property var ov
    enabled: panMa.ov.shown
    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
    property real lx: 0
    property real ly: 0
    property real lt: 0
    property bool moved: false
    onPressed: m => {
        lx = m.x; ly = m.y; lt = Date.now(); moved = false
        panMa.ov.vX = 0; panMa.ov.vY = 0
    }
    onPositionChanged: m => {
        if (!pressed) return
        const dx = m.x - lx, dy = m.y - ly, now = Date.now(), dt = Math.max(1, now - lt) / 1000
        if (Math.hypot(dx, dy) > 3) moved = true
        if (moved) {
            panMa.ov.tX -= dx / Math.max(0.2, panMa.ov.effZoom)
            panMa.ov.tY -= dy / Math.max(0.2, panMa.ov.effZoom)
            panMa.ov.camX = panMa.ov.tX; panMa.ov.camY = panMa.ov.tY
            if (!Theme.reducedMotion) {
                panMa.ov.vX = 0.6 * panMa.ov.vX + 0.4 * dx / dt
                panMa.ov.vY = 0.6 * panMa.ov.vY + 0.4 * dy / dt
                panMa.ov.camMoving = true
            }
        }
        lx = m.x; ly = m.y; lt = now
    }
    onReleased: {
        // a pointer that stood still before release must not fling the camera
        if (Date.now() - lt > 60) { panMa.ov.vX = 0; panMa.ov.vY = 0 }
        if (!moved) { panMa.ov.targetId = panMa.ov.activeId; panMa.ov.targetAddr = ""; panMa.ov.closeRequested() }
    }
    onWheel: w => {
        // vertical only (a sideways swipe used to zoom out), scaled by delta so touchpad steps stay small
        if (!w.angleDelta.y) return
        panMa.ov.motionApi.zoomBy(Math.pow(1.09, Math.max(-3, Math.min(3, w.angleDelta.y / 120))), w.x, w.y)
    }
}
