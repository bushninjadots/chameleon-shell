pragma ComponentBehavior: Bound
import QtQuick
import "CanvasMath.js" as CM

// CanvasKeys — the overview's keyboard map (ceiling trim). ov is the CanvasOverview root.
QtObject {
    id: keys
    required property var ov

    // ── Control focus chain (HUD wings, search-bar tools, DONE) ──
    function _inside(item, container) {
        for (let p = item; p; p = p.parent) if (p === container) return true
        return false
    }
    // the tab-focusable, visible, enabled controls inside container, in focus-chain order
    function focusables(container) {
        const out = []
        if (!container || !container.visible) return out
        let it = container.nextItemInFocusChain(true)
        for (let guard = 0; it && guard < 200; guard++) {
            if (_inside(it, container)) {
                if (out.indexOf(it) >= 0) break
                if (it.visible && it.enabled) out.push(it)
            } else if (out.length) break
            it = it.nextItemInFocusChain(true)
        }
        return out
    }
    // Tab / Shift+Tab from a focused control: the HUD wraps within itself; the search-bar chrome hands back to the cards
    function focusStep(item, step) {
        const inHud = keys.ov.hudOpen && _inside(item, keys.ov.hudRef)
        const list = focusables(inHud ? keys.ov.hudRef : keys.ov.chromeRef)
        const j = list.indexOf(item) + step
        if (j >= 0 && j < list.length) { list[j].forceActiveFocus(); return }
        if (inHud && list.length) { list[step > 0 ? 0 : list.length - 1].forceActiveFocus(); return }
        keys.ov.forceActiveFocus()
        const len = keys.ov.wsList.length
        if (len > 0) keys.ov.selectAt(step > 0 ? 0 : len - 1)
    }
    // keys on a focused control: Tab order, Enter/Space activate, Left/Right step a slider; anything else bubbles to the overview
    function controlKey(item, e, act, stepFn) {
        const k = e.key
        if (k === Qt.Key_Tab || k === Qt.Key_Backtab) { focusStep(item, k === Qt.Key_Backtab || (e.modifiers & Qt.ShiftModifier) ? -1 : 1); return true }
        if (act && (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)) { act(); return true }
        if (stepFn && (k === Qt.Key_Left || k === Qt.Key_Right || k === Qt.Key_Down || k === Qt.Key_Up)) {
            stepFn(k === Qt.Key_Right || k === Qt.Key_Up ? 1 : -1)
            return true
        }
        return false
    }
    function _windowWs(addr) {
        const cl = keys.ov.clients || []
        for (let i = 0; i < cl.length; i++) if (cl[i] && cl[i].address === addr && cl[i].workspace) return cl[i].workspace.id
        return -1
    }

    // the selected card's windows in reading order (left to right, then top to bottom)
    function _cardWindows() {
        const ws = keys.ov.wsList[keys.ov.selectedIdx]
        if (!ws) return []
        return (keys.ov.clients || []).filter(c => c && c.mapped !== false && c.workspace && c.workspace.id === ws.id && c.address)
            .sort((a, b) => ((a.at || [0])[0] - (b.at || [0])[0]) || ((a.at || [0, 0])[1] - (b.at || [0, 0])[1]))
    }
    // Ctrl+Left/Right: step the picked window through the selected card, starting from the active one when it is there
    function pickWindow(step) {
        const list = _cardWindows().map(c => c.address)
        if (!list.length) return
        const from = list.indexOf(keys.ov.pickAddr)
        keys.ov.keyWin = list[from < 0 ? (step > 0 ? 0 : list.length - 1) : (from + step + list.length) % list.length]
    }
    // what Delete closes: the picked window, else the active one when it sits in the selected card; never another card's
    function _closeTarget() {
        if (keys.ov.keyWin) return keys.ov.pickAddr
        return _cardWindows().some(c => c.address === keys.ov.focusedAddress) ? keys.ov.focusedAddress : ""
    }

    // where a keyboard move sent the picked window: until Hyprland reports it there, a second press steps on from that card
    property var sent: null                     // { addr, ws, until }
    function _sentWs() {
        const s = keys.sent
        return s && keys.ov.keyWin === s.addr && keys.ov.selectedId === s.ws && Date.now() < s.until ? s.ws : -1
    }

    function handleKey(e, fromSearch) {
        const k = e.key
        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        const shift = (e.modifiers & Qt.ShiftModifier) !== 0
        const searchShowing = keys.ov.query.trim().length > 0 || keys.ov.searchTab !== "ALL"

        if (k === Qt.Key_Escape) {
            if (keys.ov.drag) keys.ov.cancelDrag()
            else if (keys.ov.keyWin !== "" && !fromSearch) keys.ov.keyWin = ""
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
            const cap = keys.ov.matches.length
            if (k === Qt.Key_Down || (ctrl && k === Qt.Key_J)) { keys.ov.selIdx = (keys.ov.selIdx + 1) % cap; return true }
            if (k === Qt.Key_Up || (ctrl && k === Qt.Key_K)) { keys.ov.selIdx = (keys.ov.selIdx - 1 + cap) % cap; return true }
            if (k === Qt.Key_Return || k === Qt.Key_Enter) { keys.ov.activateMatch(keys.ov.matches[Math.min(keys.ov.selIdx, cap - 1)]); return true }
        }
        if (searchShowing && (k === Qt.Key_Return || k === Qt.Key_Enter)) return true
        if (ctrl && k === Qt.Key_K) { keys.ov.focusSearch(); return true }

        if (!fromSearch) {
            // E/H/F and 1–9 need Ctrl (above / below) so every bare letter and digit types into the search
            if (k === Qt.Key_Slash) { keys.ov.focusSearch(); return true }
            if (ctrl && k >= Qt.Key_1 && k <= Qt.Key_9) {
                const ws = k - Qt.Key_0
                keys.ov.targetId = ws
                keys.ov.targetAddr = ""
                keys.ov.goWorkspace(ws)
                return true
            }
            // any other printable key (no Ctrl/Alt) starts a search with that character
            const txt = typeof e.text === "string" ? e.text : ""
            if (txt.length === 1 && txt > " " && txt.charCodeAt(0) !== 127 && !ctrl && (e.modifiers & Qt.AltModifier) === 0) {
                keys.ov.query = txt
                keys.ov.focusSearch()
                return true
            }
            if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
                if (keys.ov.hudOpen) {
                    const hl = focusables(keys.ov.hudRef)
                    if (hl.length) hl[k === Qt.Key_Backtab || shift ? hl.length - 1 : 0].forceActiveFocus()
                    return true
                }
                const len = keys.ov.wsList.length
                const step = k === Qt.Key_Backtab || shift ? -1 : 1
                const next = keys.ov.selectedIdx + step
                // past the last (or first) card, Tab continues into the search-bar tools (and DONE in edit mode)
                const chrome = (next < 0 || next >= len) ? focusables(keys.ov.chromeRef) : []
                if (chrome.length) chrome[step > 0 ? 0 : chrome.length - 1].forceActiveFocus()
                else if (len > 0) keys.ov.selectAt((next + len) % len)
                return true
            }
            if (keys.ov.hudOpen) return false
            if (ctrl && (k === Qt.Key_Right || k === Qt.Key_Left)) { pickWindow(k === Qt.Key_Right ? 1 : -1); return true }
            const closeKey = k === Qt.Key_Delete || (ctrl && k === Qt.Key_W)
            const moveKey = shift && (k === Qt.Key_Right || k === Qt.Key_Left || k === Qt.Key_Up || k === Qt.Key_Down)
            const sentWs = moveKey ? _sentWs() : -1
            const enterKey = k === Qt.Key_Return || k === Qt.Key_Enter
            if (closeKey && e.isAutoRepeat) return true
            if (keys.ov.keyWin && !keys.ov.pickedClient && sentWs < 0 && (closeKey || moveKey || enterKey)) {
                keys.ov.keyWin = ""
                return true
            }
            if (closeKey) {
                const addr = _closeTarget()
                if (addr) { keys.ov.keyWin = ""; keys.ov.closeWindowRequested(addr) }
                return true
            }
            if (moveKey) {
                const len = keys.ov.wsList.length
                const addr = sentWs > 0 ? keys.sent.addr : keys.ov.pickAddr
                if (addr && len > 0) {
                    // relative to the window's own workspace (not the selected card); the +NEW card is a valid target
                    const ids = keys.ov.wsList.map(w => w.id)
                    const from = ids.indexOf(sentWs > 0 ? sentWs : _windowWs(addr))
                    const base = from >= 0 ? from : keys.ov.selectedIdx
                    // Left / Right follow the workspace order, Up / Down the card above or below
                    const next = k === Qt.Key_Up || k === Qt.Key_Down ? CM.directionalSlot(keys.ov.slots, base, 0, k === Qt.Key_Up ? -1 : 1)
                        : (base + (k === Qt.Key_Right ? 1 : -1) + len) % len
                    if (next < 0) return true
                    keys.ov.selectAt(next)
                    if (next !== from) keys.ov.moveWindow(addr, keys.ov.wsList[next].id, "split")
                    keys.ov.keyWin = addr   // it stays picked on its new card
                    keys.sent = { addr: addr, ws: keys.ov.wsList[next].id, until: Date.now() + 2000 }
                }
                return true
            }
            const dx = k === Qt.Key_Left ? -1 : k === Qt.Key_Right ? 1 : 0
            const dy = k === Qt.Key_Up ? -1 : k === Qt.Key_Down ? 1 : 0
            if (dx || dy) {
                keys.ov.selectAt(CM.directionalSlot(keys.ov.slots, keys.ov.selectedIdx, dx, dy))
                return true
            }
            if (enterKey && keys.ov.pickedClient) {
                keys.ov.targetId = _windowWs(keys.ov.keyWin); keys.ov.targetAddr = keys.ov.keyWin
                keys.ov.focusWindow(keys.ov.keyWin)
                return true
            }
            if (enterKey) {
                if (keys.ov.wsList.length > 0) keys.ov.activateCard(keys.ov.wsList[Math.min(keys.ov.selectedIdx, keys.ov.wsList.length - 1)])
                return true
            }
        }
        return false
    }
}
