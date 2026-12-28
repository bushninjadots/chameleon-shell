import QtQuick
import "RoomMath.js" as RM
import "RoomLayout.js" as RL

// RoomActions — the mouse in the dark room: what is under it, carrying a window to another workspace, a click.
QtObject {
    id: actions
    required property var ov                    // RoomOverview

    // the nearest window under a point, or ""
    function windowAt(x, y, except) {
        let best = "", depth = 1e9, order = -1
        const poses = ov.motion.poses, wins = ov.wins
        for (const a in poses) {
            if (a === except || !wins[a]) continue
            const d = RM.hits(poses[a], x, y, ov.width, ov.height)
            if (d > 0 && (d < depth - 0.004 || d < depth + 0.004 && wins[a].order > order)) { best = a; depth = d; order = wins[a].order }
        }
        return best
    }
    // the workspace whose place is under a point, or -1
    function placeAt(x, y) {
        let best = -1, depth = 1e9
        const planes = ov.motion.planes, W = ov.width, H = ov.height
        for (const id in planes) {
            const t = RM.touch(planes[id], x, y, W, H)
            if (t && Math.abs(t.x) <= W / 2 && Math.abs(t.y) <= H / 2 && t.d < depth) { best = Number(id); depth = t.d }
        }
        return best
    }
    function look(x, y) {
        ov.hoverAddr = ov.searching ? "" : windowAt(x, y, "")
        if (ov.nearAddr) { if (ov.hoverAddr !== ov.nearAddr) ov.hoverAddr = ""; ov.hoverWs = -1; return }
        ov.hoverWs = ov.hoverAddr ? ov.wins[ov.hoverAddr].ws : ov.searching ? -1 : placeAt(x, y)
    }
    // everything stands still again: what is under the pointer now?
    function rested() { if (ov.pointer.x >= 0 && !ov.drag && ov.open) look(ov.pointer.x, ov.pointer.y) }
    function move(x, y, modifiers) {
        ov.pointer = Qt.point(x, y)
        const d = ov.drag
        if (landing.running) return
        if (!d) { look(x, y); return }
        if (!d.moved) {
            if (Math.hypot(x - d.x0, y - d.y0) <= 8) return
            ov.drag = Object.assign({}, d, { moved: true })
        }
        const on = placeAt(x, y), floats = (modifiers & Qt.ShiftModifier) !== 0
        // among the windows there: which one is under the pointer, and which side of it (its middle joins the two as tabs)
        const t = on > 0 && ov.tiling && !floats ? RM.touch(ov.motion.planes[on], x, y, ov.width, ov.height) : null, fit = ov.fitOf(on)
        const s = t ? RL.spot(ov.wins, d.addr, on, t.x / fit, t.y / fit, ov.splitsFree) : null
        const stays = on === d.from && (floats ? !ov.tiling || ov.wins[d.addr].floating : !s || s.own === true)
        ov.dropOn = s && s.on ? s.on : ""
        ov.dropMode = floats ? "float" : ov.dropOn ? s.side : !ov.tiling && modifiers & Qt.ControlModifier ? "stack" : "split"
        ov.dropWs = stays ? -1 : on > 0 ? on : ov.newId      // let go in the open: a workspace of its own
    }
    // where a button went down; a click is a press and a release in one place, and Escape takes it back
    property var down: null
    function press(x, y, button) {
        if (landing.running) return
        down = { x: x, y: y, button: button }
        ov.pointer = Qt.point(x, y)
        look(x, y)
        if (button === Qt.RightButton) { ov.closeAddr = ov.nearAddr ? "" : ov.hoverAddr; return }
        if (button === Qt.LeftButton && ov.hoverAddr && !ov.nearAddr) ov.drag = { addr: ov.hoverAddr, from: ov.wins[ov.hoverAddr].ws, x0: x, y0: y, moved: false }
    }
    function release(x, y, button) {
        const d = ov.drag, from = down
        if (!from || from.button !== button) return
        down = null
        if (button === Qt.RightButton) { ov.closeAddr = ""; look(x, y); return }
        if (!(d && d.moved) && Math.hypot(x - from.x, y - from.y) > 8) { ov.drag = null; return }
        if (button === Qt.MiddleButton) { if (ov.hoverAddr) ov.closeWindowRequested(ov.hoverAddr); return }
        if (d && d.moved) {
            const to = ov.dropWs, mode = ov.dropMode + (ov.dropOn ? "@" + ov.dropOn : ""), w = ov.wins[d.addr]
            // it goes to the place you saw and waits there until Hyprland has put it there
            if (to > 0 && w) { landing.was = _where(w); landing.addr = d.addr; landing.restart(); ov.moveWindow(d.addr, to, mode) }
            else cancel()
            return
        }
        if (ov.nearAddr) { if (ov.hoverAddr) enter(ov.hoverAddr); else ov.closeAddr = ""; return }
        ov.drag = null
        if (d) { enter(d.addr); return }
        if (ov.searching) { if (ov.foundAddr && windowAt(x, y, "") === ov.foundAddr) ov.actions.take(ov.match); else ov.query = ""; return }
        if (ov.hoverWs > 0) visit(ov.hoverWs); else ov.closeRequested()
    }
    function cancel() { landing.stop(); down = null; ov.drag = null; ov.dropWs = -1; ov.dropOn = ""; ov.dropMode = "split"; ov.closeAddr = "" }
    function _where(w) { return [w.ws, w.x, w.y, w.w, w.h, w.tabs.length].join() }
    property Timer landing: Timer {
        property string addr: ""
        property string was: ""
        interval: 1200
        onTriggered: actions.cancel()
    }
    property Connections arrivals: Connections {
        target: actions.ov
        function onWinsChanged() {
            const l = actions.landing, w = actions.ov.wins[l.addr]
            if (l.running && (!w || actions._where(w) !== l.was)) actions.cancel()
        }
    }
    // walk in: to a window, or to a workspace
    function enter(addr) { const w = ov.wins[addr]; if (!w) return; ov.goingTo = w.ws; ov.focusWindow(addr) }
    function visit(id) { ov.goingTo = id; ov.goWorkspace(id) }
    function take(m) {
        if (!m) return
        if (m.kind === "win") enter(m.addr)
        else if (m.kind === "ws") visit(m.wsId)
        else if (m.kind === "app") ov.launchApp(m.appId)
        else if (m.cmdId === "lens") ov.runCapture("lens")
        else ov.runCapture(m.cmdId === "shot-output" ? "output" : "region")
    }
}
