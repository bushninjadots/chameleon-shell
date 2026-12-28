import QtQuick

// RoomKeys — the keyboard in the dark room. Left and Right turn, Up and Down pick a window, Enter walks in, Shift with an
// arrow takes the picked window along, Space brings a window close, Delete closes it, Tab goes round; every other key types into the search.
QtObject {
    id: keys
    required property var ov                    // RoomOverview
    property var sent: null                     // { addr, ws, until }: a keyboard move Hyprland has not reported yet

    // the front workspace's windows in reading order
    function _list() {
        const w = keys.ov.wins
        return Object.keys(w).filter(a => w[a].ws === keys.ov.frontId).sort((a, b) => (w[a].x - w[a].w / 2) - (w[b].x - w[b].w / 2) || w[a].y - w[b].y)
    }
    function pick(step) {
        const list = _list()
        if (!list.length) return
        const at = list.indexOf(keys.ov.pickAddr)
        keys.ov.keyWin = list[at < 0 ? (step > 0 ? 0 : list.length - 1) : (at + step + list.length) % list.length]
    }
    function _subject() {
        if (keys.ov.pickAddr) return keys.ov.pickAddr
        const f = keys.ov.wins[keys.ov.focusedAddress]
        return f && f.ws === keys.ov.frontId ? f.addr : ""
    }
    function carry(step) {
        const s = keys.sent, still = s && Date.now() < s.until && keys.ov.frontId === s.ws ? s : null
        const addr = still ? still.addr : _subject(), next = keys.ov.wsList[keys.ov.frontIdx + step]
        if (!addr || !next) return
        keys.ov.selectedId = next.id
        keys.ov.keyWin = addr
        keys.sent = { addr: addr, ws: next.id, until: Date.now() + 2000 }
        keys.ov.moveWindow(addr, next.id, "split")
    }
    // a closer look, at the window under the pointer or the picked one; then the arrows go on to the next, through every workspace
    function near() {
        const ov = keys.ov
        ov.closeAddr = ov.nearAddr ? "" : ov.hoverAddr || ov.pickAddr || _subject() || _list()[0] || ""
    }
    function next(step) {
        const w = keys.ov.wins, at = a => keys.ov.idxOf(w[a].ws)
        const all = Object.keys(w).sort((a, b) => at(a) - at(b) || (w[a].x - w[a].w / 2) - (w[b].x - w[b].w / 2) || w[a].y - w[b].y)
        const addr = all[(all.indexOf(keys.ov.nearAddr) + step + all.length) % all.length]
        if (w[addr].ws !== keys.ov.frontId) keys.ov.face(at(addr))
        keys.ov.closeAddr = addr
    }
    // another one of what the search found
    function choose(step) { const n = keys.ov.matches.length; if (n) keys.ov.selIdx = (Math.min(keys.ov.selIdx, n - 1) + step + n) % n }
    function handleKey(e) {
        const ov = keys.ov, k = e.key, ctrl = (e.modifiers & Qt.ControlModifier) !== 0, shift = (e.modifiers & Qt.ShiftModifier) !== 0
        if (!ov.open) return true
        const enter = k === Qt.Key_Return || k === Qt.Key_Enter
        if (k === Qt.Key_Escape) {
            if (ov.drag) ov.actions.cancel()
            else if (ov.nearAddr) ov.closeAddr = ""
            else if (ov.query !== "") ov.query = ""
            else if (ov.keyWin !== "") ov.keyWin = ""
            else ov.closeRequested()
            return true
        }
        if (ctrl && k >= Qt.Key_1 && k <= Qt.Key_9) { ov.actions.visit(k - Qt.Key_0); return true }
        if (ov.query !== "") {
            const down = k === Qt.Key_Down || k === Qt.Key_Tab || ctrl && k === Qt.Key_J, up = k === Qt.Key_Up || k === Qt.Key_Backtab || ctrl && k === Qt.Key_K
            if (down || up) { choose(down ? 1 : -1); return true }
            if (enter) { ov.actions.take(ov.match); return true }
            return false                                    // the text field edits
        }
        const dx = k === Qt.Key_Right ? 1 : k === Qt.Key_Left ? -1 : 0, dy = k === Qt.Key_Down ? 1 : k === Qt.Key_Up ? -1 : 0
        if (ov.nearAddr) {
            if (dx || dy) { next(dx || dy); return true }
            if (enter) { ov.actions.enter(ov.nearAddr); return true }
        }
        if (shift && (dx || dy)) { if (dx) carry(dx); return true }
        if (ctrl && dx) { pick(dx); return true }
        if (dx) { ov.turn(dx); return true }
        if (dy) { pick(dy); return true }
        if (k === Qt.Key_Home || k === Qt.Key_End) { ov.face(k === Qt.Key_Home ? 0 : ov.wsList.length - 1); return true }
        if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            const n = ov.wsList.length
            ov.face((ov.frontIdx + (k === Qt.Key_Backtab || shift ? -1 : 1) + n) % n)
            return true
        }
        if (enter) { if (ov.pickAddr) ov.actions.enter(ov.pickAddr); else ov.actions.visit(ov.frontId); return true }
        if (k === Qt.Key_Delete || ctrl && k === Qt.Key_W) {
            if (e.isAutoRepeat) return true
            // the pick goes on to the window beside it, so a second Delete never takes one you did not pick
            const addr = ov.nearAddr || _subject(), list = _list(), at = list.indexOf(addr)
            if (addr) { ov.closeAddr = ""; ov.keyWin = at < 0 ? "" : list[at + 1] || list[at - 1] || ""; ov.closeWindowRequested(addr) }
            return true
        }
        if (k === Qt.Key_Space) { if (!e.isAutoRepeat) near(); return true }
        if (k === Qt.Key_Slash) return true      // "/" is only a habit: you can just type
        return false
    }
}
