pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "canvas"

// GridDrag — the compact (bar) overview's window drag, matching the full canvas overview: a proxy card follows the
// pointer and the layout choices open by the target workspace (CanvasDragLayer, shared).
// The drag state the cards read (drag, dragAddr, dragActive, dropWs) stays on the GridOverview (view).
Item {
    id: dnd
    required property var view
    // CanvasDragLayer's host API
    readonly property var drag: view.drag
    readonly property string dragAddr: view.dragAddr
    readonly property int dropWs: view.dropWs
    property real dragX: 0
    property real dragY: 0
    property string dragTitle: ""
    property string dragClass: ""
    property string dragMode: "split"
    readonly property bool faultline: ShellState.layout.skin === "faultline" || (ShellState.geometry.global || {}).border === "none"
    function cardScreenRect(wsId) {
        for (let i = 0; i < view.activeRep.count; i++) {
            const c = view.activeRep.itemAt(i)
            if (c && c.wsId === wsId) { const p = c.mapToItem(dnd, 0, 0); return { x: p.x, y: p.y, w: c.width, h: c.height } }
        }
        return null
    }

    function grab(card, r, src, x, y) {
        view.drag = { rect: r, from: card.wsId, x0: x, y0: y, moved: false }
        dnd.dragX = x; dnd.dragY = y; dnd.dragMode = "split"
        dnd.dragTitle = String((r && r.title) || ""); dnd.dragClass = String((r && r.cls) || "WIN")
        view.dropWs = -1
    }
    function dragTo(x, y) {
        const d = view.drag
        if (!d) return
        dnd.dragX = x; dnd.dragY = y
        if (!d.moved) {
            if (Math.hypot(x - d.x0, y - d.y0) <= 5) return
            d.moved = true
            view.dragActive = true
            view.dragAddr = d.rect.addr || ""
        }
        const chip = layer.chipAt(x, y)
        if (chip) { dnd.dragMode = chip; return }                     // over a layout preview: keep the target
        if (layer.inChipBand(x, y) && view.dropWs > 0) return
        const c = view.cardAt(x, y)
        const next = c && c.wsId !== d.from ? c.wsId : -1
        if (next !== view.dropWs) dnd.dragMode = "split"      // every card starts from the same choice
        view.dropWs = next
    }
    function release() {
        const d = view.drag, target = view.dropWs, mode = dnd.dragMode
        view.drag = null; view.dragActive = false; view.dropWs = -1; view.dragAddr = ""
        if (!d) return
        if (!d.moved) { if (d.rect.addr) view.focusWindow(d.rect.addr); return }   // a click, not a drag
        if (target > 0 && d.rect.addr) view.moveWindow(d.rect.addr, target, mode)
    }
    function cancelDrag() {
        view.drag = null; view.dragActive = false; view.dragAddr = ""; view.dropWs = -1; dnd.dragMode = "split"
    }

    CanvasDragLayer { id: layer; anchors.fill: parent; host: dnd }
}
