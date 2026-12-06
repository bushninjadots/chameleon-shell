pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import "CanvasMath.js" as CM

// CanvasOverview — Super+Tab Spatial Workspace Canvas (plain Item so WorkspaceOverview PanelWindow and offscreen
// tests can host it identically). Combines the graduated vertical spine + flanking cards, HudFrame ">" search bar,
// Ctrl+E horizontal edit rail with live SPLIT / STACK / FLOAT drag previews, and H dual-wing Controls & Telemetry HUD.
Item {
    id: root

    // Host inputs
    property bool open: false
    property bool live: true
    property var workspaces: []
    property var clients: []
    property int activeId: -1
    property string focusedAddress: ""
    property var screenRect: ({ x: 0, y: 0, w: 1920, h: 1080 })
    property var reserved: [0, 0, 0, 0]
    property string wallpaper: ""
    property string outputName: "DP-1"
    property var appsList: []

    signal closeRequested()
    signal goWorkspace(int id)
    signal focusWindow(string addr)
    signal moveWindow(string addr, int wsId, string mode)
    signal closeWindowRequested(string addr)
    signal launchApp(string appId)
    signal runCapture(string kind)

    // Preset geometry awareness
    readonly property var globalGeo: ShellState.geometry.global || ({})
    readonly property bool faultline: ShellState.layout.skin === "faultline" || globalGeo.border === "none"
    readonly property string outputMeta: (outputName || "DP-1") + " · " + Math.round(screenRect.w || 1920) + "×" + Math.round(screenRect.h || 1080)

    // Choreography State
    property string phase: "idle"              // idle | opening | canvas | closing
    property real backdrop: 0
    property real lift: 0
    property real turn: 0
    property real spineIn: 0
    property real prog: 0
    property real unfold: 0
    property real editP: 0
    property real wsRailIn: 0
    property real hudP: 0
    property real closeP: 0
    property int targetId: -1
    property string targetAddr: ""

    readonly property real progress: phase === "idle" ? 0 : (phase === "canvas" ? 1 : Math.max(backdrop, prog * (1 - closeP)))
    readonly property real clock: phase === "idle" ? 0 : Math.max(0.01, backdrop)
    readonly property bool shown: open || phase !== "idle"

    property bool editMode: false
    property bool hudOpen: false
    property bool folded: false
    property string query: ""
    onQueryChanged: selIdx = 0
    property string searchTab: "ALL"           // ALL | WIN | APPS | CMD
    property int selIdx: 0
    property int selectedIdx: 0
    property int hoverId: -1

    property var drag: null                    // { rect, fromWs, x0, y0, px, py, moved }
    property string dragAddr: ""
    property real dragX: 0
    property real dragY: 0
    property string dragTitle: ""
    property string dragClass: ""
    property int dropWs: -1
    property string dragMode: "split"

    // Camera (world space centered around 0,0)
    property real camX: 0
    property real camY: 0
    property real camZ: 1
    property real tX: 0
    property real tY: 0
    property real tZ: 1
    property real vX: 0
    property real vY: 0
    property bool camMoving: false

    readonly property var wsList: CM.workspaceList(workspaces, activeId)
    readonly property real aspect: (screenRect.h > 0 && screenRect.w > 0) ? (screenRect.h / screenRect.w) : 0.5625
    readonly property real baseCardW: editMode ? 240 : 320
    readonly property real baseCardH: Math.round(baseCardW * aspect)
    readonly property real flankCardW: 320
    readonly property real flankCardH: Math.round(flankCardW * aspect)
    readonly property real editCardW: 240
    readonly property real editCardH: Math.round(editCardW * aspect)
    readonly property var flankSlotsList: CM.flankSlots(wsList, flankCardW, flankCardH, 210, 44)
    readonly property var editSlotsList: CM.editRowSlots(wsList, editCardW, editCardH, 18)
    readonly property var slots: editMode ? editSlotsList : flankSlotsList
    readonly property var _flankFitRect: {
        const b = CM.bounds(flankSlotsList)
        const halfW = Math.max(Math.abs(b.x), Math.abs(b.x + b.w))
        return { x: -halfW, y: b.y, w: halfW * 2, h: b.h }
    }
    readonly property bool showMediaPlate: MprisService.hasPlayer && !editMode && !hudOpen && !folded && !searchBar.resultsOpen
    readonly property real flankFitZoom: CM.fitZoom(_flankFitRect, Math.max(320, width), Math.max(240, height), 56, MprisService.hasPlayer ? 196 : 132, 112)
    readonly property real editFitZoom: CM.fitZoom(CM.bounds(editSlotsList), Math.max(320, width), Math.max(240, height), 56, 210, 112)
    readonly property real fitZoom: CM.lerp(flankFitZoom, editFitZoom, editP)
    readonly property real effZoom: fitZoom * camZ
    readonly property real fullStartZ: Math.max(1.2, Math.min(8.0, Math.max(320, width) / Math.max(1, flankCardW * Math.max(0.1, flankFitZoom))))
    readonly property real panBank: Theme.reducedMotion ? 0 : CM.clamp(-vX * 0.004, -5, 5)

    function targetCardInfo(wsId, addr) {
        const want = wsId > 0 ? wsId : activeId
        let idx = -1
        for (let i = 0; i < wsList.length; i++) {
            if (wsList[i].id === want) { idx = i; break }
        }
        if (idx < 0) idx = 0
        const fs = flankSlotsList[idx] || ({ x: 0, y: 0, w: flankCardW, h: flankCardH })
        const es = editSlotsList[idx] || fs
        const e = CM.smooth(0, 1, editP)
        let cx = CM.lerp(fs.x + fs.w * 0.5, es.x + es.w * 0.5, e)
        let cy = CM.lerp(fs.y + fs.h * 0.5, es.y + es.h * 0.5, e)
        const cw = CM.lerp(fs.w, es.w, e)
        const ch = CM.lerp(fs.h, es.h, e)
        if (addr && clients) {
            const srW = Math.max(1, Number(screenRect.w) || 1920)
            const srH = Math.max(1, Number(screenRect.h) || 1080)
            const srX = Number(screenRect.x) || 0
            const srY = Number(screenRect.y) || 0
            for (let i = 0; i < clients.length; i++) {
                const c = clients[i]
                if (!c || c.address !== addr || !c.at || !c.size) continue
                const wx = CM.clamp((c.at[0] - srX + c.size[0] * 0.5) / srW, 0, 1)
                const wy = CM.clamp((c.at[1] - srY + c.size[1] * 0.5) / srH, 0, 1)
                cx += (wx - 0.5) * cw * 0.45
                cy += (wy - 0.5) * ch * 0.45
                break
            }
        }
        const z = Math.max(1.2, Math.min(8.0, Math.max(320, width) / Math.max(1, cw * Math.max(0.1, fitZoom))))
        return { x: cx, y: cy, z: z }
    }

    readonly property var matches: CM.filterMatches(wsList, clients, appsList, query, searchTab)
    readonly property bool searchActive: query.trim().length > 0 || searchTab !== "ALL"
    readonly property var matchedWsMap: {
        const m = {}
        const list = matches || []
        for (let i = 0; i < list.length; i++) {
            if (list[i].kind === "win" && list[i].wsId > 0) m[list[i].wsId] = true
        }
        return m
    }
    readonly property int highlightedMatchWsId: {
        if (!searchActive || !matches || matches.length === 0) return -1
        const cap = Math.min(6, matches.length)
        const item = matches[Math.min(selIdx, cap - 1)]
        return (item && item.kind === "win") ? item.wsId : -1
    }
    readonly property string footerHint: {
        const wc = clients ? clients.length : 0
        return wc + (wc === 1 ? " WINDOW" : " WINDOWS") + " · / SEARCH · 1-9 JUMP · E EDIT · H HUD · F FOLD · ESC CLOSE"
    }

    function windowCount(wsId) {
        let n = 0
        const cl = clients || []
        for (let i = 0; i < cl.length; i++) if (cl[i] && cl[i].mapped !== false && cl[i].workspace && cl[i].workspace.id === wsId) n++
        return n
    }

    function cardScreenRect(wsId) {
        for (let i = 0; i < cardRep.count; i++) {
            const it = cardRep.itemAt(i)
            if (!it || it.wsId !== wsId) continue
            const p = it.mapToItem(root, 0, 0)
            return { x: p.x, y: p.y, w: it.width * worldScale.xScale, h: it.height * worldScale.yScale }
        }
        return null
    }

    function cardAtScreen(sx, sy) {
        for (let i = 0; i < cardRep.count; i++) {
            const it = cardRep.itemAt(i)
            if (!it) continue
            const p = it.mapToItem(root, 0, 0)
            const sw = it.width * worldScale.xScale
            const sh = it.height * worldScale.yScale
            if (sx >= p.x && sx <= p.x + sw && sy >= p.y && sy <= p.y + sh) return it.wsId
        }
        return -1
    }

    function resetTransient() {
        cancelDrag()
        editMode = false
        hudOpen = false
        folded = false
        query = ""
        searchTab = "ALL"
        selIdx = 0
        hoverId = -1
        targetAddr = ""
        camX = 0; camY = 0; camZ = 1
        tX = 0; tY = 0; tZ = 1
        vX = 0; vY = 0
        camMoving = false
    }

    function toggleEdit() {
        toEditAnim.stop(); toCanvasAnim.stop(); hudAnim.stop()
        editMode = !editMode
        if (editMode) {
            hudOpen = false
            if (Theme.reducedMotion || Theme.animMs(100) <= 0) hudP = 0
            else { hudAnim.to = 0; hudAnim.duration = Theme.animMs(240); hudAnim.start() }
        }
        tX = 0; tY = 0; tZ = 1; camMoving = false; vX = 0; vY = 0
        if (Theme.reducedMotion || Theme.animMs(100) <= 0) {
            camX = 0; camY = 0; camZ = 1
            editP = editMode ? 1 : 0
            spineIn = editMode ? 0 : 1
            wsRailIn = editMode ? 1 : 0
        } else if (editMode) {
            toEditAnim.restart()
        } else {
            toCanvasAnim.restart()
        }
    }
    function toggleHud() {
        hudAnim.stop(); toEditAnim.stop(); toCanvasAnim.stop()
        hudOpen = !hudOpen
        if (hudOpen) {
            folded = false
            if (editMode) {
                editMode = false
                tX = 0; tY = 0; tZ = 1; camMoving = false
                if (Theme.reducedMotion || Theme.animMs(100) <= 0) {
                    camX = 0; camY = 0; camZ = 1; editP = 0; spineIn = 1; wsRailIn = 0
                } else {
                    toCanvasAnim.restart()
                }
            }
        }
        if (Theme.reducedMotion || Theme.animMs(100) <= 0) {
            hudP = hudOpen ? 1 : 0
        } else {
            hudAnim.to = hudOpen ? 1 : 0
            hudAnim.duration = Theme.animMs(320)
            hudAnim.start()
        }
    }
    function toggleFold() {
        folded = !folded
        if (folded && hudOpen) {
            hudOpen = false
            hudAnim.stop()
            if (Theme.reducedMotion || Theme.animMs(100) <= 0) hudP = 0
            else { hudAnim.to = 0; hudAnim.duration = Theme.animMs(240); hudAnim.start() }
        }
    }
    function setSearchTab(tab) {
        searchTab = tab
        selIdx = 0
        searchBar.focusInput()
    }
    function runCommand(id) {
        if (id === "edit") toggleEdit()
        else if (id === "hud") toggleHud()
        else if (id === "fold") toggleFold()
        else if (id === "lens") runCapture("lens")
        else if (id === "shot-region") runCapture("region")
        else if (id === "shot-output") runCapture("output")
    }
    function activateCard(slot) {
        if (!slot) return
        if (slot.id > 0) { targetId = slot.id; targetAddr = ""; goWorkspace(slot.id) }
    }
    function activateMatch(m) {
        if (!m) return
        if (m.kind === "win") { targetId = m.wsId; targetAddr = m.addr || ""; focusWindow(m.addr) }
        else if (m.kind === "app") launchApp(m.appId)
        else if (m.kind === "cmd") { query = ""; searchTab = "ALL"; searchBar.blurInput(); runCommand(m.cmdId) }
    }

    // ── Drag & Drop ───────────────────────────────────────────────────────────
    function grabWindow(r, src, px, py, fromWs) {
        drag = { rect: r, fromWs: fromWs, x0: px, y0: py, px: px, py: py, moved: false }
        dragX = px
        dragY = py
        dragTitle = String((r && r.title) || "")
        dragClass = String((r && r.cls) || "WIN")
        dragMode = "split"
        dropWs = -1
    }
    function dragTo(px, py) {
        const d = drag
        if (!d) return
        d.px = px; d.py = py
        dragX = px
        dragY = py
        if (!d.moved) {
            if (Math.hypot(px - d.x0, py - d.y0) <= 6) return
            d.moved = true
            dragAddr = d.rect.addr || ""
        }
        const chipMode = dragLayer.chipAt(px, py)
        if (chipMode) {
            dragMode = chipMode
            return
        }
        if (dragLayer.inChipBand(px, py) && dropWs > 0) return
        let id = cardAtScreen(px, py)
        if (id <= 0) id = editMode ? editRail.wsAtScreen(px, py) : worldSpine.wsAtScreen(px, py)
        dropWs = (id > 0 && id !== d.fromWs) ? id : -1
    }
    function releaseDrag() {
        const d = drag
        const targetWs = dropWs
        const mode = dragMode
        drag = null
        dragAddr = ""
        dragX = 0; dragY = 0; dragTitle = ""; dragClass = ""
        dropWs = -1
        if (!d) return
        if (!d.moved) {
            if (d.rect && d.rect.addr) { targetId = d.fromWs; targetAddr = d.rect.addr; focusWindow(d.rect.addr) }
            return
        }
        if (targetWs > 0 && d.rect && d.rect.addr) {
            moveWindow(d.rect.addr, targetWs, mode)
        }
    }
    function cancelDrag() {
        drag = null; dragAddr = ""; dragX = 0; dragY = 0; dragTitle = ""; dragClass = ""; dropWs = -1; dragMode = "split"
    }

    // ── Open / Close / Mode Choreography ──────────────────────────────────────
    function stopChoreography() {
        openAnim.stop(); closeAnim.stop()
        reducedOpenAnim.stop(); reducedCloseAnim.stop()
        toEditAnim.stop(); toCanvasAnim.stop(); hudAnim.stop()
    }
    function finishClose() {
        phase = "idle"
        backdrop = 0; lift = 0; turn = 0; spineIn = 0; prog = 0; unfold = 0
        editP = 0; wsRailIn = 0; hudP = 0; closeP = 0; targetId = -1; targetAddr = ""
        resetTransient()
    }

    SequentialAnimation {
        id: openAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "backdrop"; to: 1; duration: Theme.animMs(180); easing.type: Easing.OutCubic }
            NumberAnimation { target: root; property: "lift"; to: 1; duration: Theme.animMs(200); easing.type: Easing.OutCubic }
            SequentialAnimation {
                PauseAnimation { duration: Theme.animMs(110) }
                NumberAnimation { target: root; property: "turn"; to: 1; duration: Theme.animMs(200); easing.type: Easing.InOutQuart }
                NumberAnimation { target: root; property: "spineIn"; to: 1; duration: Theme.animMs(240); easing.type: Easing.OutQuart }
            }
            NumberAnimation { target: root; property: "camZ"; to: 1; duration: Theme.animMs(360); easing.type: Easing.OutCubic }
            SequentialAnimation {
                PauseAnimation { duration: Theme.animMs(40) }
                NumberAnimation { target: root; property: "prog"; to: 1; duration: Theme.animMs(540); easing.type: Easing.InOutCubic }
            }
            SequentialAnimation {
                PauseAnimation { duration: Theme.animMs(320) }
                NumberAnimation { target: root; property: "unfold"; to: 1; duration: Theme.animMs(250); easing.type: Easing.OutQuart }
            }
        }
        ScriptAction { script: { root.phase = "canvas"; root.tZ = 1; root.camZ = 1 } }
    }

    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { id: closeCamXAnim; target: root; property: "camX"; duration: Theme.animMs(240); easing.type: Easing.InOutCubic }
            NumberAnimation { id: closeCamYAnim; target: root; property: "camY"; duration: Theme.animMs(240); easing.type: Easing.InOutCubic }
            NumberAnimation { id: closeCamZAnim; target: root; property: "camZ"; duration: Theme.animMs(240); easing.type: Easing.InOutCubic }
            NumberAnimation { target: root; property: "closeP"; to: 1; duration: Theme.animMs(240); easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "unfold"; to: 0; duration: Theme.animMs(140); easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "spineIn"; to: 0; duration: Theme.animMs(140); easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "wsRailIn"; to: 0; duration: Theme.animMs(140); easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "hudP"; to: 0; duration: Theme.animMs(140); easing.type: Easing.InCubic }
            SequentialAnimation {
                PauseAnimation { duration: Theme.animMs(170) }
                NumberAnimation { target: root; property: "backdrop"; to: 0; duration: Theme.animMs(120); easing.type: Easing.OutCubic }
            }
        }
        ScriptAction { script: root.finishClose() }
    }

    NumberAnimation {
        id: reducedOpenAnim
        target: root; property: "backdrop"; to: 1; duration: Theme.animMs(140); easing.type: Easing.OutCubic
        onFinished: root.phase = "canvas"
    }
    NumberAnimation {
        id: reducedCloseAnim
        target: root; property: "backdrop"; to: 0; duration: Theme.animMs(120); easing.type: Easing.OutCubic
        onFinished: root.finishClose()
    }

    ParallelAnimation {
        id: toEditAnim
        NumberAnimation { target: root; property: "editP"; to: 1; duration: Theme.animMs(360); easing.type: Easing.InOutCubic }
        NumberAnimation { target: root; property: "camX"; to: 0; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "camY"; to: 0; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "camZ"; to: 1; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
        SequentialAnimation {
            NumberAnimation { target: root; property: "spineIn"; to: 0; duration: Theme.animMs(150); easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "wsRailIn"; to: 1; duration: Theme.animMs(210); easing.type: Easing.OutQuart }
        }
    }
    ParallelAnimation {
        id: toCanvasAnim
        NumberAnimation { target: root; property: "editP"; to: 0; duration: Theme.animMs(360); easing.type: Easing.InOutCubic }
        NumberAnimation { target: root; property: "camX"; to: 0; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "camY"; to: 0; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "camZ"; to: 1; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
        SequentialAnimation {
            NumberAnimation { target: root; property: "wsRailIn"; to: 0; duration: Theme.animMs(150); easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "spineIn"; to: 1; duration: Theme.animMs(210); easing.type: Easing.OutQuart }
        }
    }
    NumberAnimation { id: hudAnim; target: root; property: "hudP"; duration: Theme.animMs(320); easing.type: Easing.InOutCubic }

    onOpenChanged: {
        stopChoreography()
        if (open) {
            resetTransient()
            for (let i = 0; i < wsList.length; i++) {
                if (wsList[i].id === activeId) { selectedIdx = i; break }
            }
            targetId = activeId
            targetAddr = ""
            root.forceActiveFocus()
            if (Theme.reducedMotion || Theme.animMs(100) <= 0) {
                lift = 1; turn = 1; spineIn = 1; prog = 1; unfold = 1; closeP = 0
                camX = 0; camY = 0; camZ = 1; tX = 0; tY = 0; tZ = 1
                if (Theme.animMs(140) <= 0) { backdrop = 1; phase = "canvas" }
                else { backdrop = 0; phase = "opening"; reducedOpenAnim.start() }
            } else {
                backdrop = 0; lift = 0; turn = 0; spineIn = 0; prog = 0; unfold = 0
                editP = 0; wsRailIn = 0; hudP = 0; closeP = 0
                camX = 0; camY = 0; camZ = fullStartZ; tX = 0; tY = 0; tZ = 1; camMoving = false
                phase = "opening"
                openAnim.start()
            }
        } else {
            cancelDrag()
            camMoving = false; vX = 0; vY = 0
            if (phase === "idle") return
            if (Theme.reducedMotion || Theme.animMs(100) <= 0) {
                phase = "closing"
                if (Theme.animMs(120) <= 0) finishClose()
                else reducedCloseAnim.start()
            } else {
                const info = targetCardInfo(targetId > 0 ? targetId : activeId, targetAddr)
                closeCamXAnim.to = info.x
                closeCamYAnim.to = info.y
                closeCamZAnim.to = info.z
                phase = "closing"
                closeAnim.start()
            }
        }
    }

    // ── Camera Inertia Loop (stops cleanly when settled; zero fling on reducedMotion) ─
    FrameAnimation {
        running: root.shown && root.camMoving && !Theme.reducedMotion
        onTriggered: {
            const dt = Math.min(0.05, frameTime)
            if (!panMa.pressed && Math.abs(root.vX) + Math.abs(root.vY) > 3) {
                root.tX -= root.vX * dt / Math.max(0.2, root.effZoom)
                root.tY -= root.vY * dt / Math.max(0.2, root.effZoom)
                const d = Math.exp(-dt * 6)
                root.vX *= d; root.vY *= d
            }
            const a = 1 - Math.exp(-dt * 12)
            root.camX += (root.tX - root.camX) * a
            root.camY += (root.tY - root.camY) * a
            root.camZ += (root.tZ - root.camZ) * a
            if (!panMa.pressed && Math.abs(root.vX) + Math.abs(root.vY) <= 3
                    && Math.abs(root.tX - root.camX) < 0.2
                    && Math.abs(root.tY - root.camY) < 0.2
                    && Math.abs(root.tZ - root.camZ) < 0.002) {
                root.camX = root.tX; root.camY = root.tY; root.camZ = root.tZ
                root.vX = 0; root.vY = 0; root.camMoving = false
            }
        }
    }

    function zoomBy(factor, sx, sy) {
        if (Theme.reducedMotion) {
            camZ = CM.clamp(camZ * factor, 0.45, 2.2)
            tZ = camZ
            return
        }
        const c = CM.zoomAt({ x: tX, y: tY, z: tZ }, factor, sx, sy, width, height, 0.45, 2.2)
        tX = c.x; tY = c.y; tZ = c.z; camMoving = true
    }

    // ── Keyboard Handler ──────────────────────────────────────────────────────
    focus: true
    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Spatial workspace overview")

    function handleKey(e, fromSearch) {
        const k = e.key
        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        const shift = (e.modifiers & Qt.ShiftModifier) !== 0
        const searchShowing = query.trim().length > 0 || searchTab !== "ALL"

        if (k === Qt.Key_Escape) {
            if (drag) cancelDrag()
            else if (query !== "") { query = ""; searchBar.blurInput() }
            else if (searchTab !== "ALL") { searchTab = "ALL"; searchBar.blurInput() }
            else if (fromSearch) searchBar.blurInput()
            else if (hudOpen) toggleHud()
            else if (editMode) toggleEdit()
            else { targetId = activeId; targetAddr = ""; closeRequested() }
            return true
        }
        if (ctrl && k === Qt.Key_E) { toggleEdit(); return true }
        if (ctrl && k === Qt.Key_H) { toggleHud(); return true }
        if (ctrl && k === Qt.Key_F) { toggleFold(); return true }
        if (searchShowing && matches.length > 0) {
            const cap = Math.min(6, matches.length)
            if (k === Qt.Key_Down || (ctrl && k === Qt.Key_J)) { selIdx = (selIdx + 1) % cap; return true }
            if (k === Qt.Key_Up || (ctrl && k === Qt.Key_K)) { selIdx = (selIdx - 1 + cap) % cap; return true }
            if (k === Qt.Key_Return || k === Qt.Key_Enter) { activateMatch(matches[Math.min(selIdx, cap - 1)]); return true }
        }
        if (searchShowing && (k === Qt.Key_Return || k === Qt.Key_Enter)) return true
        if (ctrl && k === Qt.Key_K) { searchBar.focusInput(); return true }

        if (!fromSearch) {
            if (k === Qt.Key_E) { toggleEdit(); return true }
            if (k === Qt.Key_H) { toggleHud(); return true }
            if (k === Qt.Key_F) { toggleFold(); return true }
            if (k === Qt.Key_Slash) { searchBar.focusInput(); return true }
            if (k >= Qt.Key_1 && k <= Qt.Key_9) {
                const ws = k - Qt.Key_0
                targetId = ws
                targetAddr = ""
                goWorkspace(ws)
                return true
            }
            if (shift && (k === Qt.Key_Right || k === Qt.Key_Left)) {
                if (focusedAddress && wsList.length > 0) {
                    const d = k === Qt.Key_Right ? 1 : -1
                    const next = (selectedIdx + d + wsList.length) % wsList.length
                    selectedIdx = next
                    moveWindow(focusedAddress, wsList[next].id, "split")
                }
                return true
            }
            if (k === Qt.Key_Tab || k === Qt.Key_Right || k === Qt.Key_Down) {
                if (wsList.length > 0) selectedIdx = (selectedIdx + 1) % wsList.length
                return true
            }
            if (k === Qt.Key_Backtab || k === Qt.Key_Left || k === Qt.Key_Up) {
                if (wsList.length > 0) selectedIdx = (selectedIdx - 1 + wsList.length) % wsList.length
                return true
            }
            if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                if (wsList.length > 0) activateCard(wsList[Math.min(selectedIdx, wsList.length - 1)])
                return true
            }
        }
        return false
    }

    Keys.onPressed: e => { if (handleKey(e, false)) e.accepted = true }

    // ── GPU Dot Grid Backdrop ─────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        visible: root.shown
        opacity: root.backdrop
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.92)
    }
    ShaderEffect {
        id: backdropShader
        anchors.fill: parent
        visible: root.shown && root.width > 0 && root.height > 0
        opacity: root.backdrop
        fragmentShader: Qt.resolvedUrl("../../../components/shaders/canvas-grid.frag.qsb")
        readonly property vector2d res: Qt.vector2d(Math.max(1, root.width), Math.max(1, root.height))
        readonly property vector2d cam: Qt.vector2d(root.camX, root.camY)
        readonly property real zoom: root.effZoom
        readonly property real glowStrength: root.faultline ? 0.14 : 0.22
        readonly property color baseColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.92)
        readonly property color accentColor: Theme.signal
        readonly property color dotColor: root.faultline ? Theme.text : Theme.signal
    }

    // Background pan & zoom input (behind cards & HUD)
    MouseArea {
        id: panMa
        anchors.fill: parent
        enabled: root.shown
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
        property real lx: 0
        property real ly: 0
        property real lt: 0
        property bool moved: false
        onPressed: m => {
            lx = m.x; ly = m.y; lt = Date.now(); moved = false
            root.vX = 0; root.vY = 0
        }
        onPositionChanged: m => {
            if (!pressed) return
            const dx = m.x - lx, dy = m.y - ly, now = Date.now(), dt = Math.max(1, now - lt) / 1000
            if (Math.hypot(dx, dy) > 3) moved = true
            if (moved) {
                root.tX -= dx / Math.max(0.2, root.effZoom)
                root.tY -= dy / Math.max(0.2, root.effZoom)
                root.camX = root.tX; root.camY = root.tY
                if (!Theme.reducedMotion) {
                    root.vX = 0.6 * root.vX + 0.4 * dx / dt
                    root.vY = 0.6 * root.vY + 0.4 * dy / dt
                    root.camMoving = true
                }
            }
            lx = m.x; ly = m.y; lt = now
        }
        onReleased: {
            if (!moved) { root.targetId = root.activeId; root.targetAddr = ""; root.closeRequested() }
        }
        onWheel: w => {
            const factor = w.angleDelta.y > 0 ? 1.09 : 0.91
            root.zoomBy(factor, w.x, w.y)
        }
    }

    // ── Ghost Bar -> Vertical Spine Lift & 3D Roll Twist ──────────────────────
    Item {
        id: ghostBar
        readonly property real barW: Math.min(920, Math.max(420, root.width - 96))
        readonly property real barH: Math.max(26, Math.min(44, ShellState.topBarReservedHeight > 0 ? ShellState.topBarReservedHeight - 8 : 32))
        readonly property real startY: (ShellState.topBarReservedHeight > 0 ? 6 : 12) + barH * 0.5
        readonly property real endY: root.height * 0.5 + 18
        readonly property real spineH: Math.max(240, 380 * root.fitZoom)
        visible: root.shown && root.phase === "opening" && root.backdrop > 0.01 && root.turn < 0.999 && !Theme.reducedMotion
        width: CM.lerp(CM.lerp(barW, Math.round(barW * 0.62), root.lift), spineH, root.turn)
        height: Math.max(1, CM.lerp(CM.lerp(barH, 22, root.lift), 1, root.turn))
        x: root.width * 0.5 - width * 0.5
        y: CM.lerp(startY, endY, root.lift) - height * 0.5
        rotation: 90 * root.turn
        opacity: root.backdrop * (1 - 0.15 * root.turn)
        z: 18
        transform: Rotation {
            origin.x: ghostBar.width * 0.5
            origin.y: ghostBar.height * 0.5
            axis { x: 1; y: 0; z: 0 }
            angle: 70 * Math.sin(root.turn * Math.PI)
        }

        Rectangle {
            anchors.fill: parent
            radius: root.faultline ? 0 : Math.round(height * 0.35 * (1 - root.turn))
            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.92 * (1 - root.turn))
            border.width: root.turn < 0.85 ? 1 : 0
            border.color: Theme.hairline
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width
            height: 1
            color: Theme.signal
            opacity: 0.35 + 0.65 * root.turn
        }
    }

    // ── Spatial World (Cards + Spine) ─────────────────────────────────────────
    Item {
        id: world
        visible: root.shown
        opacity: Theme.reducedMotion ? root.backdrop : Math.min(1, root.backdrop * 1.4)
        anchors.fill: parent

        Item {
            id: stageWorld
            x: Math.round(root.width / 2 - root.camX * root.effZoom)
            y: Math.round(root.height / 2 - root.camY * root.effZoom + (18 + 6 * root.editP) * (1 - root.closeP) * root.prog)
            transform: Scale {
                id: worldScale
                origin.x: 0; origin.y: 0
                xScale: root.effZoom
                yScale: root.effZoom
            }

            // Central Vertical Spine in world space (Canvas mode; flips cleanly into HUD spine on H)
            CanvasSpine {
                id: worldSpine
                visible: root.spineIn > 0.01 && root.hudP < 0.5
                host: root
                editMode: false
                reveal: root.spineIn
                flipAngle: Theme.reducedMotion ? 0 : (root.hudP * 180)
                x: -78
                y: -210
                width: 156
                height: 430
                spineLength: 380
                opacity: root.spineIn * Math.max(0, 1 - root.hudP * 2) * (root.folded ? 0.55 : 1.0)
            }

            Repeater {
                id: cardRep
                model: root.wsList
                CanvasCard {
                    required property var modelData
                    required property int index
                    host: root
                    flankSlot: root.flankSlotsList[index] || ({ id: modelData.id, name: modelData.name, isNew: modelData.isNew, x: 0, y: 0, w: root.flankCardW, h: root.flankCardH, side: 1 })
                    editSlot: root.editSlotsList[index] || flankSlot
                    cardIndex: index
                }
            }
        }
    }

    // ── Screen-Space Top HudFrame Search Bar + Unfolded Edit Rail ─────────────
    CanvasSearchBar {
        id: searchBar
        visible: root.shown && root.unfold > 0.01
        opacity: root.unfold
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(18 - (Theme.reducedMotion ? 0 : 12 * (1 - root.unfold)))
        host: root
    }

    // Compact Now Playing plate directly below SearchBar (auto-hides when nothing playing, search, edit, fold, or HUD)
    Item {
        id: mediaPlate
        visible: root.shown && root.unfold > 0.01 && MprisService.hasPlayer && root.editP < 0.95 && root.hudP < 0.95 && !root.folded && !searchBar.resultsOpen
        opacity: root.unfold * Math.max(0, 1 - root.editP) * Math.max(0, 1 - root.hudP)
        anchors.horizontalCenter: parent.horizontalCenter
        y: searchBar.y + searchBar.height + 10
        width: 460; height: 50

        CanvasSurface { anchors.fill: parent; bgAlpha: 0.90 }
        Rectangle { x: 0; y: 0; width: 2; height: parent.height; color: Theme.signal }

        Column {
            x: 14; y: 7; width: parent.width - 120
            spacing: 1
            Text { text: qsTr("NOW PLAYING"); font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.letterSpacing: 1.8; color: Theme.signal }
            Text {
                width: parent.width
                text: MprisService.hasPlayer ? MprisService.title : qsTr("Nothing playing")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.DemiBold
                color: Theme.text
            }
        }

        Row {
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            spacing: 3
            Repeater {
                model: 12
                Rectangle {
                    required property int index
                    readonly property real amp: (AudioService.spectrum && AudioService.spectrum.length)
                        ? Number(AudioService.spectrum[index % AudioService.spectrum.length]) || 0 : 0
                    width: 2.5
                    height: Math.round(5 + 22 * Math.max(0.14, amp))
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    color: Theme.signal
                    opacity: index % 3 === 0 ? 0.95 : 0.6
                }
            }
        }
    }

    // Horizontal Edit Rail (screen-space directly below SearchBar)
    CanvasSpine {
        id: editRail
        visible: root.shown && root.wsRailIn > 0.01 && !searchBar.resultsOpen
        anchors.horizontalCenter: parent.horizontalCenter
        y: searchBar.y + searchBar.height + 12
        width: Math.min(1140, Math.max(540, root.width - 72))
        height: 54
        railWidth: width
        reveal: root.wsRailIn
        host: root
        editMode: true
    }

    // Bottom System Telemetry Strip (auto-hidden when HUD or Fold is active)
    Item {
        id: sysPlate
        visible: root.shown && root.unfold > 0.01 && root.hudP < 0.95 && !root.folded
        opacity: root.unfold * Math.max(0, 1 - root.hudP)
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(root.height - height - 22 + (Theme.reducedMotion ? 0 : 14 * (1 - root.unfold)))
        width: Math.min(680, root.width - 48)
        height: 52

        CanvasSurface { anchors.fill: parent; bgAlpha: 0.92 }
        Rectangle { x: parent.width - 2; y: 0; width: 2; height: parent.height; color: Theme.signal }

        SystemClock { id: minClock; precision: SystemClock.Minutes; enabled: root.shown && !root.hudOpen && !root.folded }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            Repeater {
                model: [
                    { k: qsTr("TIME"), v: Qt.formatDateTime(ChronoService.zoned(minClock.date), ShellState.layout.clockFormat || "HH:mm"), hot: false },
                    { k: qsTr("CPU"), v: Math.round((SystemStats.cpu || 0) * 100) + "%", hot: (SystemStats.cpu || 0) > 0.8 },
                    { k: qsTr("MEM"), v: Math.round((SystemStats.mem || 0) * 100) + "%", hot: (SystemStats.mem || 0) > 0.85 },
                    { k: qsTr("POWER"), v: BatteryWatch.present ? Math.round(Math.max(0, BatteryWatch.pct) * 100) + "%" : "AC", hot: false },
                    { k: qsTr("SIGNAL"), v: NotificationService.unreadCount > 0 ? qsTr("%1 UNREAD").arg(NotificationService.unreadCount) : qsTr("QUIET"), hot: NotificationService.unreadCount > 0 }
                ]
                Item {
                    id: sCell
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle { visible: sCell.index > 0; x: 0; y: 12; width: 1; height: 28; color: Theme.hairline }
                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: sCell.modelData.k; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.letterSpacing: 1.6; color: Theme.textSecondary }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: sCell.modelData.v; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold; color: sCell.modelData.hot ? Theme.signal : Theme.text }
                    }
                }
            }
        }
    }

    // Center-Aligned Spine Inside Dual-Wing HUD + HUD Wings
    CanvasSpine {
        visible: root.shown && root.hudP >= 0.45
        opacity: Math.max(0, Math.min(1, (root.hudP - 0.5) * 2))
        reveal: 1
        flipAngle: Theme.reducedMotion ? 0 : ((root.hudP - 1) * 180)
        host: root
        editMode: false
        x: Math.round(root.width / 2 - 78)
        y: Math.round(root.height / 2 - 210)
        width: 156; height: 420; spineLength: 370
    }
    CanvasHud {
        anchors.fill: parent
        host: root
    }

    // Floating Drag Proxy & SPLIT / STACK / FLOAT Drop Chips
    CanvasDragLayer {
        id: dragLayer
        anchors.fill: parent
        host: root
    }
}
