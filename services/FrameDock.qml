pragma Singleton
import QtQuick
import Quickshell
import "frame/FrameRoom.js" as FrameRoom
import "widgets/FrameShapes.js" as FrameShapes

// FrameDock — the widget editor and the screen frame: a widget dragged to an edge connects to it and hangs from the frame, one
// dragged away lets go and stands on the desktop. While editing, the frame draws the bays (widgets/frame/FramePanels.qml) and
// the editor draws the widgets in them, at the places they will have.
Singleton {
    id: root
    property var rooms: ({})          // output → { o: the frame's opening, margin, bars: rectangles in the way, crew, ground }, while editing
    property var docking: null        // { output, id, spot }: the dragged widget is at an edge, and connects there when dropped
    property var lifted: null         // { output, id }: a widget is being dragged, its old place is free

    function setRoom(output, room) {
        if (JSON.stringify(rooms[output] ?? null) === JSON.stringify(room)) return
        const next = Object.assign({}, rooms)
        if (room) next[output] = room; else delete next[output]
        rooms = next
    }
    function _shapes(r, w) { return FrameShapes.shapes(w, r.o[2] - r.o[0], r.o[3] - r.o[1], r.margin, r.crew) }

    // output → widget id → the spot it hangs at
    readonly property var seats: {
        const out = {}
        if (!WidgetLayoutService.editMode) return out
        for (const name in rooms) {
            const r = rooms[name], mine = {}
            const list = WidgetLayoutService.frameWidgets(name).slice().sort((a, b) => FrameShapes.rank(a.type) - FrameShapes.rank(b.type))
            const blocks = r.bars.concat(WidgetLayoutService.deskWidgets(name)).map(b => ({ r: b, gap: FrameRoom.PANEL_GAP }))
            const at = FrameRoom.homes(r.o, list.map(w => ({ id: w.id, edge: w.edge || "", rect: w, shapes: _shapes(r, w) })), blocks, r.margin)
            for (const id in at) if (!at[id].folded) mine[id] = at[id]
            out[name] = mine
        }
        return out
    }
    function seat(output, id) { return seats[output]?.[id] ?? null }
    // the edge it hangs from as the editor shows it now, "" for none
    function edgeOf(output, id) {
        if (docking && docking.id === id && docking.output === output) return docking.spot.edge
        return lifted && lifted.id === id && lifted.output === output ? "" : seat(output, id)?.edge ?? ""
    }

    // the widgets as the editor shows them
    function shown(output) {
        return WidgetLayoutService.widgetsFor(output).map(w => {
            const s = seat(output, w.id)
            return s ? Object.assign({}, w, FrameRoom.rect(rooms[output].o, s), { style: s.style }) : w
        })
    }

    // a widget is dragged to "raw", its rectangle before anything holds it back, with the pointer (px, py); returns the rectangle it takes at an edge, or null
    function drag(output, widget, raw, loose) {
        const r = rooms[output]
        lifted = { output: output, id: widget.id }
        if (!r || loose) { docking = null; return null }
        const mine = seats[output] ?? {}, blocks = r.bars.concat(WidgetLayoutService.deskWidgets(output).filter(w => w.id !== widget.id),
            Object.keys(mine).filter(id => id !== widget.id).map(id => FrameRoom.rect(r.o, mine[id]))).map(b => ({ r: b, gap: FrameRoom.PANEL_GAP }))
        const spot = FrameRoom.dock(r.o, raw, e => _shapes(r, Object.assign({}, widget, { edge: e })), blocks, r.margin, docking?.id === widget.id ? docking.spot.edge : "")
        docking = spot ? { output: output, id: widget.id, spot: spot } : null
        return spot ? FrameRoom.rect(r.o, spot) : null
    }
    // a hanging widget gets another size: its bay follows, and it stays at its edge
    function resize(output, id, size) {
        const s = docking ? docking.spot : seat(output, id), r = rooms[output]
        if (!s || !r) return size
        const flat = s.edge === "top" || s.edge === "bottom"
        const spot = Object.assign({}, s, { w: size.w, h: size.h, at: flat ? size.x + size.w / 2 : size.y + size.h / 2 })
        lifted = { output: output, id: id }
        docking = { output: output, id: id, spot: spot }
        return FrameRoom.rect(r.o, spot)
    }
    function resized(widget) {
        const r = FrameRoom.rect(rooms[docking.output].o, docking.spot), size = asSaved(widget, docking.spot.edge, r)
        return { x: r.x + (r.w - size.w) / 2, y: r.y + (r.h - size.h) / 2, w: size.w, h: size.h, edge: docking.spot.edge }
    }
    // an upright visualiser is saved lying down, as it is on the desktop
    function upright(widget, edge) { return widget.type === "visualizer" && (edge === "left" || edge === "right") }
    function limits(widget, edge, spec) {
        return upright(widget, edge) ? Object.assign({}, spec, { minW: spec.minH, minH: spec.minW, maxW: spec.maxH, maxH: spec.maxW }) : spec
    }
    function asSaved(widget, edge, size) {
        return upright(widget, edge) ? { w: size.h, h: size.w } : { w: size.w, h: size.h }
    }

    // what dropping it there saves; "at" is its rectangle on the desktop when it is at no edge
    function dropped(widget, at) {
        if (docking && docking.id === widget.id) {
            const r = FrameRoom.rect(rooms[docking.output].o, docking.spot)
            return { x: r.x + (r.w - widget.w) / 2, y: r.y + (r.h - widget.h) / 2, w: widget.w, h: widget.h, place: "frame", edge: docking.spot.edge }
        }
        return Object.assign({ x: at.x, y: at.y }, widget.place === "frame" ? { place: "desktop", edge: "" } : {})
    }
    function done() { docking = null; lifted = null }

    // the arrow keys: along its edge a hanging widget moves, away from it it lets go
    function nudge(output, w, dx, dy) {
        const s = seat(output, w.id)
        if (!s) return { x: w.x + dx, y: w.y + dy }
        const inward = s.edge === "left" ? dx : s.edge === "right" ? -dx : s.edge === "top" ? dy : -dy
        if (inward < 0) return {}
        if (inward === 0) return { x: w.x + dx, y: w.y + dy, edge: s.edge }
        return { x: w.x + Math.sign(dx) * 32, y: w.y + Math.sign(dy) * 32, place: "desktop", edge: "" }
    }
}
