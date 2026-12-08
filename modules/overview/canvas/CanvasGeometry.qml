pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "CanvasMath.js" as CM

// CanvasGeometry — screen/world rects for the CanvasOverview host (ceiling trim). ov is the CanvasOverview root.
QtObject {
    id: geo
    required property var ov

    function targetCardInfo(wsId, addr) {
        const want = wsId > 0 ? wsId : geo.ov.activeId
        let idx = -1
        for (let i = 0; i < geo.ov.wsList.length; i++) {
            if (geo.ov.wsList[i].id === want) { idx = i; break }
        }
        if (idx < 0) idx = 0
        const fs = geo.ov.flankSlotsList[idx] || ({ x: 0, y: 0, w: geo.ov.flankCardW, h: geo.ov.flankCardH })
        const es = geo.ov.editSlotsList[idx] || fs
        const e = CM.smooth(0, 1, geo.ov.editP)
        let cx = CM.lerp(fs.x + fs.w * 0.5, es.x + es.w * 0.5, e)
        let cy = CM.lerp(fs.y + fs.h * 0.5, es.y + es.h * 0.5, e)
        const cw = CM.lerp(fs.w, es.w, e)
        const ch = CM.lerp(fs.h, es.h, e)
        if (addr && geo.ov.clients) {
            const srW = Math.max(1, Number(geo.ov.screenRect.w) || 1920)
            const srH = Math.max(1, Number(geo.ov.screenRect.h) || 1080)
            const srX = Number(geo.ov.screenRect.x) || 0
            const srY = Number(geo.ov.screenRect.y) || 0
            for (let i = 0; i < geo.ov.clients.length; i++) {
                const c = geo.ov.clients[i]
                if (!c || c.address !== addr || !c.at || !c.size) continue
                const wx = CM.clamp((c.at[0] - srX + c.size[0] * 0.5) / srW, 0, 1)
                const wy = CM.clamp((c.at[1] - srY + c.size[1] * 0.5) / srH, 0, 1)
                cx += (wx - 0.5) * cw * 0.45
                cy += (wy - 0.5) * ch * 0.45
                break
            }
        }
        const z = Math.max(1.2, Math.min(8.0, Math.max(320, geo.ov.width) / Math.max(1, cw * Math.max(0.1, geo.ov.fitZoom))))
        return { x: cx, y: cy, z: z }
    }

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
