pragma ComponentBehavior: Bound
import QtQuick
import "CanvasMath.js" as CM

// CanvasKeys — the overview's keyboard map (ceiling trim). ov is the CanvasOverview root.
QtObject {
    id: keys
    required property var ov

    function handleKey(e, fromSearch) {
        const k = e.key
        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        const shift = (e.modifiers & Qt.ShiftModifier) !== 0
        const searchShowing = keys.ov.query.trim().length > 0 || keys.ov.searchTab !== "ALL"

        if (k === Qt.Key_Escape) {
            if (keys.ov.drag) keys.ov.cancelDrag()
            else if (keys.ov.query !== "") { keys.ov.query = ""; keys.ov.blurSearch() }
            else if (keys.ov.searchTab !== "ALL") { keys.ov.searchTab = "ALL"; keys.ov.blurSearch() }
            else if (fromSearch) keys.ov.blurSearch()
            else if (keys.ov.hudOpen) keys.ov.toggleHud()
            else if (keys.ov.editMode) keys.ov.toggleEdit()
            else { keys.ov.targetId = keys.ov.activeId; keys.ov.targetAddr = ""; keys.ov.closeRequested() }
            return true
        }
        if (ctrl && k === Qt.Key_E) { keys.ov.toggleEdit(); return true }
        if (ctrl && k === Qt.Key_H) { keys.ov.toggleHud(); return true }
        if (ctrl && k === Qt.Key_F) { keys.ov.toggleFold(); return true }
        if (searchShowing && keys.ov.matches.length > 0) {
            const cap = Math.min(6, keys.ov.matches.length)
            if (k === Qt.Key_Down || (ctrl && k === Qt.Key_J)) { keys.ov.selIdx = (keys.ov.selIdx + 1) % cap; return true }
            if (k === Qt.Key_Up || (ctrl && k === Qt.Key_K)) { keys.ov.selIdx = (keys.ov.selIdx - 1 + cap) % cap; return true }
            if (k === Qt.Key_Return || k === Qt.Key_Enter) { keys.ov.activateMatch(keys.ov.matches[Math.min(keys.ov.selIdx, cap - 1)]); return true }
        }
        if (searchShowing && (k === Qt.Key_Return || k === Qt.Key_Enter)) return true
        if (ctrl && k === Qt.Key_K) { keys.ov.focusSearch(); return true }

        if (!fromSearch) {
            if (k === Qt.Key_E) { keys.ov.toggleEdit(); return true }
            if (k === Qt.Key_H) { keys.ov.toggleHud(); return true }
            if (k === Qt.Key_F) { keys.ov.toggleFold(); return true }
            if (k === Qt.Key_Slash) { keys.ov.focusSearch(); return true }
            if (k >= Qt.Key_1 && k <= Qt.Key_9) {
                const ws = k - Qt.Key_0
                keys.ov.targetId = ws
                keys.ov.targetAddr = ""
                keys.ov.goWorkspace(ws)
                return true
            }
            if (keys.ov.hudOpen) return false
            if (shift && (k === Qt.Key_Right || k === Qt.Key_Left)) {
                if (keys.ov.focusedAddress && keys.ov.wsList.length > 0) {
                    const d = k === Qt.Key_Right ? 1 : -1
                    const next = (keys.ov.selectedIdx + d + keys.ov.wsList.length) % keys.ov.wsList.length
                    keys.ov.selectAt(next)
                    keys.ov.moveWindow(keys.ov.focusedAddress, keys.ov.wsList[next].id, "split")
                }
                return true
            }
            const dx = k === Qt.Key_Left ? -1 : k === Qt.Key_Right ? 1 : 0
            const dy = k === Qt.Key_Up ? -1 : k === Qt.Key_Down ? 1 : 0
            if (dx || dy) {
                keys.ov.selectAt(CM.directionalSlot(keys.ov.slots, keys.ov.selectedIdx, dx, dy))
                return true
            }
            if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
                const len = keys.ov.wsList.length
                const step = k === Qt.Key_Backtab || shift ? -1 : 1
                if (len > 0) keys.ov.selectAt((keys.ov.selectedIdx + step + len) % len)
                return true
            }
            if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                if (keys.ov.wsList.length > 0) keys.ov.activateCard(keys.ov.wsList[Math.min(keys.ov.selectedIdx, keys.ov.wsList.length - 1)])
                return true
            }
        }
        return false
    }
}
