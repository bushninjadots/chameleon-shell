pragma ComponentBehavior: Bound
import QtQuick

// CanvasGeometry — screen/world rects for the CanvasOverview host (ceiling trim). ov is the CanvasOverview root.
QtObject {
    id: geo
    required property var ov

    function windowCount(wsId) {
        let n = 0
        const cl = geo.ov.clients || []
        for (let i = 0; i < cl.length; i++) if (cl[i] && cl[i].mapped !== false && cl[i].workspace && cl[i].workspace.id === wsId) n++
        return n
    }

    function cardScreenRect(wsId) {
        for (let i = 0; i < geo.ov.cardRepRef.count; i++) {
            const it = geo.ov.cardRepRef.itemAt(i)
            if (!it || it.wsId !== wsId) continue
            const p0 = it.mapToItem(geo.ov, 0, 0), p1 = it.mapToItem(geo.ov, it.width, it.height)
            return { x: p0.x, y: p0.y, w: Math.max(1, p1.x - p0.x), h: Math.max(1, p1.y - p0.y) }
        }
        return null
    }

    // every card's screen rect in one pass over the repeater ({ wsId: rect }) — for per-tick consumers
    function cardScreenRects() {
        const out = {}
        for (let i = 0; i < geo.ov.cardRepRef.count; i++) {
            const it = geo.ov.cardRepRef.itemAt(i)
            if (!it) continue
            const p0 = it.mapToItem(geo.ov, 0, 0), p1 = it.mapToItem(geo.ov, it.width, it.height)
            out[it.wsId] = { x: p0.x, y: p0.y, w: Math.max(1, p1.x - p0.x), h: Math.max(1, p1.y - p0.y) }
        }
        return out
    }

    function spineNodePositions() {
        return geo.ov.hudOpen ? geo.ov.hudSpineRef.nodeScreenPositions()
            : (geo.ov.editMode ? geo.ov.editRailRef.nodeScreenPositions() : geo.ov.worldSpineRef.nodeScreenPositions())
    }

    function spineNodePos(wsId) {
        return geo.ov.hudOpen ? geo.ov.hudSpineRef.nodeScreenPos(wsId)
            : (geo.ov.editMode ? geo.ov.editRailRef.nodeScreenPos(wsId) : geo.ov.worldSpineRef.nodeScreenPos(wsId))
    }

    function spineSpanScreenRect() {
        return geo.ov.hudOpen ? geo.ov.hudSpineRef.spineSpanScreenRect()
            : (geo.ov.editMode ? geo.ov.editRailRef.spineSpanScreenRect() : geo.ov.worldSpineRef.spineSpanScreenRect())
    }

    function dropSlotScreenRect(wsId) {
        for (let i = 0; i < geo.ov.cardRepRef.count; i++) {
            const it = geo.ov.cardRepRef.itemAt(i)
            if (it && it.wsId === wsId) return it.dropSlotScreenRect()
        }
        return null
    }

    function newCardScreenRect() {
        for (let i = 0; i < geo.ov.wsList.length; i++) {
            if (geo.ov.wsList[i] && geo.ov.wsList[i].isNew) return cardScreenRect(geo.ov.wsList[i].id)
        }
        return null
    }

    function cardAtScreen(sx, sy) {
        for (let i = 0; i < geo.ov.cardRepRef.count; i++) {
            const it = geo.ov.cardRepRef.itemAt(i)
            if (!it) continue
            const p0 = it.mapToItem(geo.ov, 0, 0), p1 = it.mapToItem(geo.ov, it.width, it.height)
            if (sx >= p0.x && sx <= p1.x && sy >= p0.y && sy <= p1.y) return it.wsId
        }
        return -1
    }
}
