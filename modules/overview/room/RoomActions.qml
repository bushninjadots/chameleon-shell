import QtQuick
import "RoomMath.js" as RM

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
        ov.dropMode = modifiers & Qt.ShiftModifier ? "float" : modifiers & Qt.ControlModifier ? "stack" : "split"
        const on = placeAt(x, y)
        ov.dropWs = on === d.from ? -1 : on > 0 ? on : ov.newId      // let go in the open: a workspace of its own
    }
    function press(x, y, button) {
        ov.pointer = Qt.point(x, y)
        look(x, y)
        if (button === Qt.LeftButton && ov.hoverAddr) ov.drag = { addr: ov.hoverAddr, from: ov.wins[ov.hoverAddr].ws, x0: x, y0: y, moved: false }
    }
    function release(x, y, button) {
        const d = ov.drag
        if (button === Qt.MiddleButton) { if (ov.hoverAddr) ov.closeWindowRequested(ov.hoverAddr); return }
        if (d && d.moved) {
            const to = ov.dropWs, mode = ov.dropMode
            // it stays in your hand until Hyprland has it on its new workspace, so it flies there from where you let go
            if (to > 0 && ov.wins[d.addr]) { ov.dropWs = -1; landing.addr = d.addr; landing.ws = to; landing.restart(); ov.moveWindow(d.addr, to, mode) }
            else cancel()
            return
        }
        ov.drag = null
        if (d) { enter(d.addr); return }
        if (ov.searching) { ov.query = ""; return }
        if (ov.hoverWs > 0) visit(ov.hoverWs); else ov.closeRequested()
    }
    function cancel() { landing.stop(); ov.drag = null; ov.dropWs = -1; ov.dropMode = "split" }
    property Timer landing: Timer {
        property string addr: ""
        property int ws: -1
        interval: 1200
        onTriggered: actions.cancel()
    }
    property Connections arrivals: Connections {
        target: actions.ov
        function onWinsChanged() {
            const l = actions.landing, w = actions.ov.wins[l.addr]
            if (l.running && (!w || w.ws === l.ws)) actions.cancel()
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
