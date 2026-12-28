pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import "CanvasMath.js" as CM
import "CanvasSearch.js" as CS

// CanvasOverview — Super+Tab Spatial Workspace Canvas (plain Item so WorkspaceOverview PanelWindow and offscreen
// tests can host it identically). Combines the graduated vertical spine + flanking cards, HudFrame ">" search bar,
// Ctrl+E horizontal edit rail with live SPLIT / STACK / FLOAT drag previews, and H dual-wing Controls & Telemetry HUD.
Item {
    id: root

    // Host inputs
    property bool open: false
    property bool live: true
    property var workspaces: []
    property var takenIds: []                  // every workspace id on every monitor (for the +NEW id)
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
    readonly property bool borderless: globalGeo.border === "none"
    readonly property string outputMeta: (outputName || "DP-1") + " · " + Math.round(screenRect.w || 1920) + "×" + Math.round(screenRect.h || 1080)

    // Choreography State
    property string phase: "idle"              // idle | opening | canvas | closing
    property real backdrop: 0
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
    readonly property string overviewInkMode: { const m = (ShellState.layout || {}).overviewInk || "full"; return InkLevel.off ? "off" : InkLevel.light && m === "full" ? "subtle" : m }
    readonly property bool inkActive: shown && overviewInkMode !== "off" && !Theme.reducedMotion

    property bool editMode: false
    property bool hudOpen: false
    property bool folded: false
    property string query: ""
    onQueryChanged: selIdx = 0
    property string searchTab: "ALL"           // ALL | WIN | APPS | CMD
    property int selIdx: 0
    // selection is kept by workspace id so a workspace added or removed while open can't retarget it (OVERVIEW-1);
    // when the selected one disappears it falls back to the active workspace, then the first card
    property int selectedId: -1
    readonly property int selectedIdx: {
        const ids = wsList.map(w => w.id)
        const at = ids.indexOf(selectedId)
        if (at >= 0) return at
        const act = ids.indexOf(activeId)
        return act >= 0 ? act : 0
    }
    function selectAt(i) { if (i >= 0 && i < wsList.length) { selectedId = wsList[i].id; motion.revealSlot(slots[i]) } }
    // a window picked with the keyboard inside the selected card (Ctrl+Left/Right, CanvasKeys); "" = none. The card
    // highlights it instead of the active window; Enter focuses it, Delete closes it, Shift+Left/Right moves it.
    property string keyWin: ""
    onSelectedIdChanged: keyWin = ""
    onOpenChanged: keyWin = ""
    // A client can move or disappear while the overview is open. Never retarget
    // a pending keyboard action to another card or the newly focused window.
    readonly property var pickedClient: keyWin ? clients.find(c => c && c.address === keyWin
        && c.mapped !== false && c.workspace?.id === wsList[selectedIdx]?.id) || null : null
    readonly property string pickAddr: keyWin ? (pickedClient ? keyWin : "") : focusedAddress
    property int hoverId: -1
    property string hoverAddr: ""              // the window under the pointer: the search bar's foot names it
    readonly property var hoverClient: hoverAddr && !drag ? clients.find(c => c && c.address === hoverAddr) || null : null

    property var drag: null                    // { rect, fromWs, x0, y0, px, py, moved }
    property string dragAddr: ""
    property real dragX: 0
    property real dragY: 0
    property string dragTitle: ""
    property string dragClass: ""
    property int dropWs: -1
    property string dragMode: "split"
    // a dropped window stays faded on its old card until Hyprland has moved it (or the wait runs out)
    property var landing: null                 // { addr, ws }
    onClientsChanged: if (landing && clients.some(c => c && c.address === landing.addr && c.workspace?.id === landing.ws)) landing = null
    Timer { interval: 1500; running: root.landing !== null; onTriggered: root.landing = null }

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

    readonly property int wsCap: 12
    readonly property var wsList: CM.workspaceList(workspaces, activeId, takenIds, wsCap)
    readonly property int hiddenWsCount: CM.workspaceOverflow(workspaces, activeId, wsCap)
    readonly property real aspect: (screenRect.h > 0 && screenRect.w > 0) ? (screenRect.h / screenRect.w) : 0.5625
    readonly property real cardLabelH: Math.round(Theme.sizeRead * 1.9) + 9   // the label under each card and its gap
    readonly property real cardGapY: cardLabelH + 16
    readonly property real spineGap: 210
    // beyond 400 a card may only grow while the drop choices still fit beside it (CanvasDragLayer)
    readonly property real cardMaxW: Math.max(400, Math.min(640, width / 2 - spineGap / 2 - dragLayer.sideRoom))
    readonly property var flankFit: CM.flankFit(wsList, Math.max(320, width) - 112, Math.max(240, height) - canvasTop - bottomClear, aspect,
        spineGap, cardGapY, cardLabelH, cardMaxW)
    readonly property real flankCardW: flankFit.w
    readonly property real flankCardH: Math.round(flankCardW * aspect)
    readonly property real editCardW: Math.floor(Math.min(cardMaxW, Math.max(150, (Math.max(320, width) - 112 + 18) / Math.max(1, wsList.length) - 18)))
    readonly property real editCardH: Math.round(editCardW * aspect)
    readonly property var flankSlotsList: CM.flankSlots(wsList, flankCardW, flankCardH, spineGap, cardGapY, flankFit.cols)
    readonly property var editSlotsList: CM.editRowSlots(wsList, editCardW, editCardH, 18)
    readonly property var slots: editMode ? editSlotsList : flankSlotsList
    readonly property var _flankFitRect: {
        const b = CM.bounds(flankSlotsList)
        const halfW = Math.max(Math.abs(b.x), Math.abs(b.x + b.w))
        return { x: -halfW, y: b.y, w: halfW * 2, h: b.h + cardLabelH }
    }
    readonly property bool showMediaPlate: MprisService.hasPlayer && !editMode && !hudOpen && !folded && !chrome.searchBar.resultsOpen
    // room the search bar (without results), the now-playing plate or the one-row rail take at the top, the readings below
    readonly property real barFoot: 18 + chrome.searchBar.restHeight
    readonly property real canvasTop: barFoot + (MprisService.hasPlayer ? 60 : 0) + 24
    readonly property real editTop: barFoot + 66 + 24
    readonly property real topClear: editMode ? editTop : canvasTop
    readonly property real bottomClear: 100
    // cap at 1.0 so cards, 1px borders and footer text render crisp 1:1 instead of upscaling fuzzily
    readonly property real flankFitZoom: Math.min(1.0, CM.fitZoom(_flankFitRect, Math.max(320, width), Math.max(240, height), 56, canvasTop, bottomClear))
    readonly property real editFitZoom: Math.min(1.0, CM.fitZoom(CM.bounds(editSlotsList), Math.max(320, width), Math.max(240, height), 56, editTop, bottomClear))
    readonly property real fitZoom: CM.lerp(flankFitZoom, editFitZoom, editP)
    readonly property real effZoom: fitZoom * camZ
    readonly property real panBank: Theme.reducedMotion ? 0 : CM.clamp(-vX * 0.004, -5, 5)

    readonly property var matches: searchActive ? CS.filterMatches(wsList, clients, appsList, query, searchTab) : []
    readonly property bool searchActive: query.trim().length > 0 || searchTab !== "ALL"
    readonly property var matchedWsMap: {
        const m = {}
        const list = matches || []
        for (let i = 0; i < list.length; i++) {
            if (list[i].wsId > 0) m[list[i].wsId] = true
        }
        return m
    }
    readonly property int highlightedMatchWsId: {
        if (!searchActive || !matches || matches.length === 0) return -1
        return matches[Math.min(selIdx, matches.length - 1)].wsId
    }

    // ── Extracted collaborators (ceiling trim; each root takes this host as `ov`) ──
    readonly property var cardRepRef: cardRep
    readonly property var worldSpineRef: worldSpine
    readonly property var hudSpineRef: hudSpine
    readonly property var editRailRef: chrome.editRail
    readonly property var dragLayerRef: dragLayer
    readonly property var hudRef: hud
    readonly property var chromeRef: chrome
    readonly property var motionApi: motion
    readonly property bool panPressed: panMa.pressed
    CanvasGeometry { id: geometry; ov: root }
    CanvasActions { id: actions; ov: root }
    CanvasKeys { id: keysApi; ov: root }
    CanvasMotion { id: motion; ov: root }

    function windowCount(wsId) { return geometry.windowCount(wsId) }
    function cardScreenRect(wsId) { return geometry.cardScreenRect(wsId) }
    function spineNodePos(wsId) { return geometry.spineNodePos(wsId) }
    function cardScreenRects() { return geometry.cardScreenRects() }
    function spineNodePositions() { return geometry.spineNodePositions() }
    function spineSpanScreenRect() { return geometry.spineSpanScreenRect() }
    function dropSlotScreenRect(wsId) { return geometry.dropSlotScreenRect(wsId) }
    function newCardScreenRect() { return geometry.newCardScreenRect() }
    function cardAtScreen(sx, sy) { return geometry.cardAtScreen(sx, sy) }
    function resetTransient() { actions.resetTransient() }
    function toggleEdit() { actions.toggleEdit() }
    function toggleHud() { actions.toggleHud() }
    function toggleFold() { actions.toggleFold() }
    function setSearchTab(tab) { actions.setSearchTab(tab) }
    function runCommand(id) { actions.runCommand(id) }
    function activateCard(slot) { actions.activateCard(slot) }
    function activateMatch(m) { actions.activateMatch(m) }
    function grabWindow(r, src, px, py, fromWs) { actions.grabWindow(r, src, px, py, fromWs) }
    function dragTo(px, py) { actions.dragTo(px, py) }
    function releaseDrag() { actions.releaseDrag() }
    function cancelDrag() { actions.cancelDrag() }
    function handleKey(e, fromSearch) { return keysApi.handleKey(e, fromSearch) }
    function controlKey(item, e, act, step) { return keysApi.controlKey(item, e, act, step) }
    function focusSearch() { chrome.searchBar.focusInput() }
    function blurSearch() { chrome.searchBar.blurInput() }
    // ── Keyboard Handler ──────────────────────────────────────────────────────
    focus: true
    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Workspace overview")

    Keys.onPressed: e => { if (keysApi.handleKey(e, false)) e.accepted = true }

    // ── GPU Dot Grid Backdrop ─────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        visible: root.shown && !backdropShader.visible
        opacity: root.backdrop
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, root.overviewInkMode !== "off" ? 0.22 : 0.58)
    }
    // the Silk backdrop (OverviewSilkBackdrop: same field as the wallpaper switcher)
    OverviewSilkBackdrop {
        id: backdropShader
        anchors.fill: parent
        host: root
        inkLayer: inkLayer
        // overview ink "off" is the low-power setting: the flat scrim above replaces the Silk field
        visible: root.shown && root.width > 0 && root.height > 0 && root.overviewInkMode !== "off"
        opacity: root.backdrop
    }

    // Background pan & zoom input (behind cards & HUD)
    CanvasPanArea { id: panMa; ov: root; anchors.fill: parent }

    // Living-ink halo + spine tendrils behind spatial workspace world
    OverviewInkLayer {
        id: inkLayer
        anchors.fill: parent
        z: 2
        host: root
        front: frontInk
    }

    // ── Spatial World (Cards + Spine) ─────────────────────────────────────────
    Item {
        id: world
        z: 10
        visible: root.shown
        scale: Theme.reducedMotion ? 1.0 : (1.0 - 0.035 * root.closeP)
        opacity: Theme.reducedMotion ? root.backdrop : Math.min(1, root.backdrop * 1.15) * (1 - CM.smooth(0.08, 0.95, root.closeP))
        anchors.fill: parent

        Item {
            id: stageWorld
            x: Math.round(root.width / 2 - root.camX * root.effZoom)
            y: Math.round(root.height / 2 - root.camY * root.effZoom + ((CM.lerp(root.canvasTop, root.editTop, root.editP) - root.bottomClear - root.cardLabelH) * 0.5))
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
                opacity: root.spineIn * (Theme.reducedMotion ? root.backdrop : 1) * Math.max(0, 1 - root.hudP * 2) * (root.folded ? 0.55 : 1.0)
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

    CanvasChrome { id: chrome; ov: root; anchors.fill: parent }

    // Center-Aligned Spine Inside Dual-Wing HUD + HUD Wings
    CanvasSpine {
        id: hudSpine
        z: 26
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
        id: hud
        z: 26
        anchors.fill: parent
        host: root
    }

    // Front living-ink pass (drag tethers, drop-slot/search/new morphs, closing edge ripple)
    OverviewInkMarks {
        id: frontInk
        anchors.fill: parent
        z: 18
        visible: root.inkActive && inkLayer.hasFrontWork
        opacity: 1 - root.closeP
        Rectangle {
            readonly property var wave: { inkLayer.inkTime; return inkLayer.ripple() }     // a new one on every ink tick
            visible: wave !== null
            x: wave ? wave.rect.x - wave.pad - wave.line / 2 : 0; y: wave ? wave.rect.y - wave.pad - wave.line / 2 : 0
            width: wave ? wave.rect.w + wave.pad * 2 + wave.line : 0; height: wave ? wave.rect.h + wave.pad * 2 + wave.line : 0
            color: "transparent"
            border { width: wave ? wave.line : 0; color: Qt.alpha(Theme.signal, wave ? wave.alpha : 0); pixelAligned: false }
        }
    }

    // Floating Drag Proxy & SPLIT / STACK / FLOAT Drop Chips
    CanvasDragLayer {
        id: dragLayer
        anchors.fill: parent
        z: 36
        host: root
    }
}
