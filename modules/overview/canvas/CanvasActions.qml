pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// CanvasActions — mode toggles, search actions and window drag/drop for the CanvasOverview host (ceiling trim).
QtObject {
    id: actions
    required property var ov

    function resetTransient() {
        cancelDrag()
        ov.editMode = false
        ov.hudOpen = false
        ov.folded = false
        ov.query = ""
        ov.searchTab = "ALL"
        ov.selIdx = 0
        ov.hoverId = -1
        ov.hoverAddr = ""
        ov.landing = null
        ov.targetAddr = ""
        ov.camX = 0; ov.camY = 0; ov.camZ = 1
        ov.tX = 0; ov.tY = 0; ov.tZ = 1
        ov.vX = 0; ov.vY = 0
        ov.camMoving = false
    }

    // a mode change hides controls that may hold keyboard focus: hand it back to the overview (the search field keeps it)
    function _refocus() { if (!ov.chromeRef.searchBar.inputFocused) ov.forceActiveFocus() }

    // mode toggles wait for the open choreography: openAnim also drives spineIn and resets the camera
    function toggleEdit() {
        if (ov.phase !== "canvas") return
        ov.motionApi.stopModeAnims()
        ov.editMode = !ov.editMode
        _refocus()
        if (ov.editMode) {
            ov.hudOpen = false
            if (Theme.reducedMotion || Theme.animMs(100) <= 0) ov.hudP = 0
            else ov.motionApi.hudTo(0, 145, Easing.InCubic)
        }
        ov.tX = 0; ov.tY = 0; ov.tZ = 1; ov.camMoving = false; ov.vX = 0; ov.vY = 0
        if (Theme.reducedMotion || Theme.animMs(100) <= 0) {
            ov.camX = 0; ov.camY = 0; ov.camZ = 1
            ov.editP = ov.editMode ? 1 : 0
            ov.spineIn = ov.editMode ? 0 : 1
            ov.wsRailIn = ov.editMode ? 1 : 0
        } else if (ov.editMode) {
            ov.motionApi.toEdit()
        } else {
            ov.motionApi.toCanvas()
        }
    }
    function toggleHud() {
        if (ov.phase !== "canvas") return
        ov.motionApi.stopModeAnims()
        ov.hudOpen = !ov.hudOpen
        _refocus()
        if (ov.hudOpen) {
            ov.folded = false
            if (ov.editMode) {
                ov.editMode = false
                ov.tX = 0; ov.tY = 0; ov.tZ = 1; ov.camMoving = false; ov.vX = 0; ov.vY = 0
                if (Theme.reducedMotion || Theme.animMs(100) <= 0) {
                    ov.camX = 0; ov.camY = 0; ov.camZ = 1; ov.editP = 0; ov.spineIn = 1; ov.wsRailIn = 0
                } else {
                    ov.motionApi.toCanvas()
                }
            }
        }
        if (Theme.reducedMotion || Theme.animMs(100) <= 0) {
            ov.hudP = ov.hudOpen ? 1 : 0
        } else {
            ov.motionApi.hudTo(ov.hudOpen ? 1 : 0, ov.hudOpen ? 175 : 135,
                               ov.hudOpen ? Easing.OutCubic : Easing.InCubic)
        }
    }
    function toggleFold() {
        ov.folded = !ov.folded
        _refocus()
        if (ov.folded && ov.hudOpen) {
            ov.hudOpen = false
            if (Theme.reducedMotion || Theme.animMs(100) <= 0) ov.hudP = 0
            else ov.motionApi.hudTo(0, 145, Easing.InCubic)
        }
    }
    function setSearchTab(tab) {
        ov.searchTab = tab
        ov.selIdx = 0
        ov.focusSearch()
    }
    function runCommand(id) {
        if (id === "edit") toggleEdit()
        else if (id === "hud") toggleHud()
        else if (id === "fold") toggleFold()
        else if (id === "lens") ov.runCapture("lens")
        else if (id === "shot-region") ov.runCapture("region")
        else if (id === "shot-output") ov.runCapture("output")
    }
    function activateCard(slot) {
        if (!slot) return
        if (slot.id > 0) { ov.targetId = slot.id; ov.targetAddr = ""; ov.goWorkspace(slot.id) }
    }
    function activateMatch(m) {
        if (!m) return
        if (m.kind === "win") { ov.targetId = m.wsId; ov.targetAddr = m.addr || ""; ov.focusWindow(m.addr) }
        else if (m.kind === "ws") activateCard({ id: m.wsId })
        else if (m.kind === "app") ov.launchApp(m.appId)
        else if (m.kind === "cmd") { ov.query = ""; ov.searchTab = "ALL"; ov.blurSearch(); runCommand(m.cmdId) }
    }

    // ── Drag & Drop ──
    function grabWindow(r, src, px, py, fromWs) {
        ov.drag = { rect: r, fromWs: fromWs, x0: px, y0: py, px: px, py: py, moved: false }
        ov.dragX = px
        ov.dragY = py
        ov.dragTitle = String((r && r.title) || "")
        ov.dragClass = String((r && r.cls) || "WIN")
        ov.dragMode = "split"
        ov.dropWs = -1
    }
    function dragTo(px, py) {
        const d = ov.drag
        if (!d) return
        d.px = px; d.py = py
        ov.dragX = px
        ov.dragY = py
        if (!d.moved) {
            if (Math.hypot(px - d.x0, py - d.y0) <= 6) return
            d.moved = true
            ov.dragAddr = d.rect.addr || ""
        }
        const chipMode = ov.dragLayerRef.chipAt(px, py)
        if (chipMode) {
            ov.dragMode = chipMode
            return
        }
        if (ov.dragLayerRef.inChipBand(px, py) && ov.dropWs > 0) return
        let id = ov.cardAtScreen(px, py)
        if (id <= 0) id = ov.editMode ? ov.editRailRef.wsAtScreen(px, py) : ov.worldSpineRef.wsAtScreen(px, py)
        const next = (id > 0 && id !== d.fromWs) ? id : -1
        if (next !== ov.dropWs) ov.dragMode = "split"      // every card starts from the same choice
        ov.dropWs = next
    }
    function releaseDrag() {
        const d = ov.drag
        const targetWs = ov.dropWs
        const mode = ov.dragMode
        ov.drag = null
        ov.dragAddr = ""
        ov.dragX = 0; ov.dragY = 0; ov.dragTitle = ""; ov.dragClass = ""
        ov.dropWs = -1
        if (!d) return
        if (!d.moved) {
            if (d.rect && d.rect.addr) { ov.targetId = d.fromWs; ov.targetAddr = d.rect.addr; ov.focusWindow(d.rect.addr) }
            return
        }
        if (targetWs > 0 && d.rect && d.rect.addr) {
            ov.landing = { addr: d.rect.addr, ws: targetWs }
            ov.moveWindow(d.rect.addr, targetWs, mode)
        }
    }
    function cancelDrag() {
        ov.drag = null; ov.dragAddr = ""; ov.dragX = 0; ov.dragY = 0; ov.dragTitle = ""; ov.dragClass = ""
        ov.dropWs = -1; ov.dragMode = "split"
    }
}
