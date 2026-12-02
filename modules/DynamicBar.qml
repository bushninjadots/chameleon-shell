pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs.services
import qs.components
import "./bar/BarGeometry.js" as BarGeometry
import "./bar/NotchFit.js" as NotchFit
import "./bar/ModuleCatalog.js" as Catalog
import "./bento/BentoLogic.js" as BentoLogic
import qs.modules.bar   // registers the folder so modules loaded by URL find BarLabel / Module
import qs.modules.island

// DynamicBar — dual-edge parametric bar ("top" or "bottom") in any topology:
//   top:    islands | frameless | pill | notch | full  (+ floating / flush / center-flush + per-module split)
//   bottom: off (unmapped) | ruler (22px whisper calibration strip) | islands | dock | notched (upward mirrored notches)
PanelWindow {
    id: win
    readonly property var dotSettings: ShellState.geometry.dotVisualizer?.[barId] || ({})
    readonly property bool dotListening: visible && activeBar && !isRuler && shape !== "frameless"
                                         && !Ui.editMode && !AudioService.muted && dotSettings.dotEnabled === true
                                         && (dotSettings.dotIntensity ?? 0.65) > 0
    // Restarting the timer toggles running. Keep the renderer mounted across those transitions.
    property bool dotPlaying: false
    readonly property bool dotEnabled: dotListening && dotPlaying
    readonly property point dotPointer: dotHover.hovered ? dotHover.point.position : Qt.point(-1, -1)
    HoverHandler { id: dotHover; enabled: win.dotEnabled && win.dotSettings.dotPointer !== false }
    Timer { id: dotSilence; interval: 450; onTriggered: win.dotPlaying = false }
    function noteDotAudio() {
        if (!AudioService.spectrum.some(level => level > 0.02)) return
        dotPlaying = true
        dotSilence.restart()
    }
    Connections {
        target: AudioService
        enabled: win.dotListening
        function onSpectrumChanged() { win.noteDotAudio() }
    }
    onDotListeningChanged: {
        if (dotListening) noteDotAudio()
        else {
            dotSilence.stop()
            dotPlaying = false
        }
    }
    QtObject {
        property bool holding: win.dotListening
        onHoldingChanged: AudioService.spectrumUsers += holding ? 1 : -1
        Component.onDestruction: if (holding) AudioService.spectrumUsers--
    }

    property string barId: "top"
    property string edge: barId === "bottom" ? "bottom" : "top"
    readonly property bool isBottom: edge === "bottom"
    readonly property bool vertical: false
    readonly property bool isCorner: false
    readonly property real screenOriginX: 0
    readonly property real screenOriginY: isBottom && screen ? (screen.height - height) : 0
    readonly property var cfg: ShellState.bar(barId)
    readonly property string outputName: screen ? screen.name : ""
    readonly property var activeProfile: BarGeometry.effectiveProfile(ShellState.layout.screenProfiles, outputName, screen ? screen.width : 1920, screen ? screen.devicePixelRatio : 1)
    // CHAM-27 frame mode for this bar: fused | tabs | floating | none. "In frame" (fused, tabs) = no own chassis or zone.
    readonly property string frameMode: ShellState.frameModeOf(barId)
    readonly property bool bezelMerged: frameMode === "fused" || frameMode === "tabs"
    readonly property real frameRim: isBottom ? ShellState.bezelRimBottom : ShellState.bezelRimTop
    readonly property real tabBase: BarGeometry.tabBaseDepth(cfg, isBottom, ShellState.bezelCfg)
    readonly property real frameReach: frameMode === "none" ? 0 : BarGeometry.tabReach(cfg, barId, frameMode, ShellState.bezelCfg, ShellState.layout.moduleOverrides || {}, activeProfile)
    readonly property var barMetrics: BarGeometry.metrics(cfg, isBottom, activeProfile, bezelMerged)
    readonly property bool isRuler: barMetrics.ruler
    readonly property bool activeBar: barMetrics.active || dragTargetsHere
    readonly property string shape: barMetrics.shape
    readonly property string barMode: barMetrics.mode
    readonly property string attach: barMetrics.attach
    readonly property bool centerFlush: attach === "center-flush"
    readonly property bool single: barMetrics.single
    readonly property real rawInset: barMetrics.inset
    readonly property real inset: bezelMerged ? ShellState.bezelWidth + 12 : ((shape === "full" && attach === "flush") ? 0 : rawInset)
    readonly property real islandGap: BarGeometry.numberOr(cfg.islandGap, 8)
    readonly property real barH: barMetrics.height
    readonly property bool dragTargetsHere: Boolean(Ui.notchDrag && Ui.notchDrag.targetEdge === barId)
    readonly property real dragNotchExtra: dragTargetsHere ? 64 : 0
    readonly property bool compactPressure: width > 0 && (width < 1360 || (width < 1480 && ((cfg.left || []).length + (cfg.center || []).length + (cfg.right || []).length) >= 9))
    // Wave 1 prismatic rim: opt-in per bar/preset (geometry "prismRim"); never on ruler, frameless or bezel-merged bars.
    readonly property bool prismRimOn: ShellState.barValue(barId, "prismRim") === true && !isRuler && shape !== "frameless" && !bezelMerged
    // Wave 2: droplet bevel rides with the rim; one glint per bar, fired only by discrete events
    GlintPulse { id: barGlint; active: win.visible && win.prismRimOn }
    readonly property real glintValue: barGlint.value
    readonly property bool anyPanelOpen: drawerOpen || bentoView !== ""
    onAnyPanelOpenChanged: if (anyPanelOpen) barGlint.trigger()          // panel open
    onPrismRimOnChanged: if (prismRimOn) barGlint.trigger()              // glass phase lock
    Connections {
        target: NetworkService
        function onConnectedChanged() { if (NetworkService.connected) barGlint.trigger() }   // device connect
    }
    readonly property point windowOrigin: screen ? Qt.point(screen.x, isBottom ? screen.y + screen.height - height : screen.y) : Qt.point(0, 0)
    readonly property var rawNotches: frameMode === "tabs" ? [] : BarGeometry.notches(cfg, isBottom, barMetrics)
    readonly property var baseNotches: {
        const d = Ui.notchDrag
        if (!d || frameMode === "tabs") return rawNotches
        if (d.barId === barId && d.targetEdge === barId) {
            return rawNotches.map((n, i) => i === d.index ? Object.assign({}, n, {
                edge: isBottom ? "top" : "bottom", pos: d.pos, width: d.width, depth: d.depth, slope: d.slope, radius: d.radius, curve: d.curve
            }) : n)
        }
        if (d.targetEdge === barId && d.barId !== barId) {
            return rawNotches.concat([{ edge: isBottom ? "top" : "bottom", pos: d.pos, width: d.width, depth: d.depth, slope: d.slope, radius: d.radius, curve: d.curve }])
        }
        return rawNotches
    }
    readonly property bool reservesEdge: ShellState.loaded && ShellState.barGeometryReady && activeBar && cfg.exclusiveZone !== false && !bezelMerged
    readonly property real barExtent: Math.max(BarGeometry.extent(cfg, barId, barMetrics, ShellState.layout.moduleOverrides || {}) + floatRimY,
                                               frameReach > 0 ? Math.ceil(frameRim + frameReach) : 0)
    // ── bar-level hover-reveal ("bar peek") ─────────────────────────────────────────────────────
    readonly property var revealCfg: cfg.reveal || ({})
    readonly property string revealMode: revealCfg.mode || "all"          // all | center | left | right | center-left | center-right | edges
    readonly property string revealTrigger: revealCfg.trigger || "pinned" // pinned | module | edge
    readonly property string revealTriggerMod: revealCfg.triggerModule || "clock"
    readonly property string revealOrigin: revealCfg.origin || "center"   // center | edge | slide-y
    readonly property int revealOpenMs: revealCfg.openDelayMs !== undefined ? Math.max(0, Number(revealCfg.openDelayMs)) : 60
    readonly property int revealCloseMs: revealCfg.closeDelayMs !== undefined ? Math.max(100, Number(revealCfg.closeDelayMs)) : 650
    readonly property bool revealClickPin: revealCfg.clickPin !== false
    readonly property var revealEvents: Array.isArray(revealCfg.peekOnEvents) ? revealCfg.peekOnEvents : []

    function isSectionPinned(sec) {
        if (revealMode === "all") return true
        if (revealMode === "center") return sec === "center"
        if (revealMode === "left") return sec === "left"
        if (revealMode === "right") return sec === "right"
        if (revealMode === "center-left") return sec === "center" || sec === "left"
        if (revealMode === "center-right") return sec === "center" || sec === "right"
        if (revealMode === "edges") return sec === "left" || sec === "right"
        return true
    }

    property bool _motionReady: false
    Timer { interval: 1500; running: true; onTriggered: win._motionReady = true }

    property var _openExpanders: ({})
    readonly property bool anyExpanderOpen: Object.keys(_openExpanders).length > 0
    function notifyExpander(mk, on) {
        const next = Object.assign({}, _openExpanders)
        if (on) next[mk] = true
        else delete next[mk]
        _openExpanders = next
    }

    property var _revealHoverZones: ({})
    readonly property bool revealHovered: Object.keys(_revealHoverZones).length > 0
    property bool revealHoverOpen: false
    property bool revealPinned: false
    property bool revealEventPeek: false
    readonly property bool revealActive: revealMode === "all" || keyMode || revealHoverOpen || revealPinned || revealEventPeek
                                      || anyExpanderOpen || (Ui.previewBarReveal && (!Ui.previewRevealBarId || Ui.previewRevealBarId === barId)) || Ui.editMode
                                      || drawerOpen || bentoView !== ""
    property real revealFrac: revealActive ? 1.0 : 0.0
    Behavior on revealFrac { NumberAnimation { duration: Theme.animMs(230); easing.type: Easing.OutCubic } }

    function setRevealZoneHover(zone, hovered) {
        const next = Object.assign({}, _revealHoverZones)
        if (hovered) next[zone] = true
        else delete next[zone]
        _revealHoverZones = next
    }
    onRevealHoveredChanged: {
        if (revealMode === "all") return
        if (revealHovered) {
            revealCloseTimer.stop()
            if (!revealHoverOpen) {
                if (revealOpenMs <= 0) revealHoverOpen = true
                else revealOpenTimer.restart()
            }
        } else {
            revealOpenTimer.stop()
            if (revealHoverOpen) revealCloseTimer.restart()
        }
    }
    Timer { id: revealOpenTimer; interval: Math.max(1, win.revealOpenMs); onTriggered: if (win.revealHovered) win.revealHoverOpen = true }
    Timer { id: revealCloseTimer; interval: win.revealCloseMs; onTriggered: if (!win.revealHovered) win.revealHoverOpen = false }
    Timer { id: revealPeekTimer; interval: 2600; onTriggered: win.revealEventPeek = false }

    // ── morphing / foldable notch ("fold-in" | "extend" | "fold-away" | "static") ───────────────
    readonly property var nmCfg: cfg.notchMotion || ({})
    readonly property string nmBehavior: nmCfg.behavior || "static"
    readonly property string nmTrigger: nmCfg.trigger || "hover+click"
    readonly property int nmOpenMs: nmCfg.openDelayMs !== undefined ? Math.max(0, Number(nmCfg.openDelayMs)) : 60
    readonly property int nmCloseMs: nmCfg.closeDelayMs !== undefined ? Math.max(100, Number(nmCfg.closeDelayMs)) : 650
    readonly property real nmExtDepth: nmCfg.extendDepth !== undefined ? Math.max(8, BarGeometry.numberOr(nmCfg.extendDepth, 22)) : 22
    readonly property real nmExtWidth: nmCfg.extendWidth !== undefined ? Math.max(0, Number(nmCfg.extendWidth)) : 140
    readonly property var nmModules: Array.isArray(nmCfg.modules) ? nmCfg.modules.filter(k => k && !ShellState.isExpanderKey(k)) : []
    readonly property var nmEvents: Array.isArray(nmCfg.peekOnEvents) ? nmCfg.peekOnEvents : []
    readonly property int nmHoldMs: nmCfg.peekHoldMs !== undefined ? Math.max(500, Number(nmCfg.peekHoldMs)) : 3000

    property bool notchHovered: false
    property bool notchPinned: false
    property bool notchEventPeek: false
    readonly property real notchProgress: notchMotionHost.progressOf(0)

    function triggerBarEvent(kind) {
        if (!_motionReady) return
        if (revealMode !== "all" && revealEvents.indexOf(kind) >= 0) {
            revealEventPeek = true
            revealPeekTimer.restart()
        }
    }
    Connections {
        target: NotificationService
        function onUnreadCountChanged() { if (NotificationService.unreadCount > 0) win.triggerBarEvent("notifications") }
    }
    Connections {
        target: AudioService
        function onVolumeChanged() { win.triggerBarEvent("volume") }
        function onMutedChanged() { win.triggerBarEvent("volume") }
    }
    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() { win.triggerBarEvent("workspace") }
    }
    Connections {
        target: Mpris.players
        function onValuesChanged() { win.triggerBarEvent("music") }
    }

    // effective (animated) bays come from NotchFit.effectiveBay so each notch can auto-hide or expand independently.
    readonly property var notchList: baseNotches.length === 0 ? []
        : (dragTargetsHere ? baseNotches : baseNotches.map((n, i) =>
            NotchFit.effectiveBay(n, notchMotionHost.progressOf(i), nmBehavior, nmExtDepth, nmExtWidth, notchMotionHost.contentWidthOf(i))))
    // FR-07: fused plate cuts the same bays the bar draws, but only while per-bay motion or edit drag changes their shape.
    readonly property var plateBays: (frameMode === "fused" && (notchMotionHost.anyDynamic || dragTargetsHere))
        ? NotchFit.plateBays(notchList, isBottom ? "" : "bottom") : []
    readonly property real notchDepth: notchList.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0)
    readonly property real maxNotchDepth: baseNotches.reduce((m, n) => Math.max(m, Number(n.depth) || 0,
        ((n.behavior || nmBehavior) === "extend" ? ((Number(n.depth) || 0) + (n.extendDepth !== undefined ? Number(n.extendDepth) : nmExtDepth)) : 0),
        (Array.isArray(n.modules) && n.modules.length > 0 && (n.behavior || nmBehavior) === "fold-in" ? Math.max(Number(n.depth) || 0, 32) : 0)), 0)
    readonly property var flatEdgeCorners: isBottom
        ? ({ bl: { radius: 0, chamfer: 0 }, br: { radius: 0, chamfer: 0 } })
        : ({ tl: { radius: 0, chamfer: 0 }, tr: { radius: 0, chamfer: 0 } })
    readonly property string density: {
        const pd = barMetrics.density || ""
        const baseD = ShellState.barValue(barId, "density") || "compact"
        if (pd === "icon" || width < 640) return "icon"
        if ((pd === "compact" || width < 900) && baseD === "full") return "compact"
        return pd || baseD
    }

    function modOv(section, key) {
        return (ShellState.layout.moduleOverrides || {})[win.barId + "." + section + "." + key] || {}
    }
    function isModSplit(section, key) {
        const ov = modOv(section, key)
        return BarGeometry.ownsIsland(ov)
    }
    property bool drawerOpen: false
    property bool drawerKeyboardOpened: false
    Loader {
        id: drawer
        onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: drawer failed to load"); win.drawerOpen = false }
    }
    // swapping Bento <-> Tactical Island: the closing popup's focus grab has to be gone before the next one starts,
    // or Hyprland clears the new grab and that popup closes at once (seen intermittently in QA) — wait one short beat
    onDrawerOpenChanged: {
        // the media drawer grows out of the clock island it belongs to (set before the drawer loads)
        if (drawerOpen && drawerOpener && drawerOpener.hostInfo) drawerHost = drawerOpener.hostInfo()
        else if (!drawerOpen) drawerHost = null
        const hadBento = bentoView !== ""
        const hadKeys = keyMode
        if (drawerOpen) drawerKeyboardOpened = hadKeys
        if (drawerOpen) { bentoView = ""; Ui.islandPopup = ""; Ui.barKeys = ""; barPopouts.close() }
        if (drawerOpen && (hadBento || hadKeys)) popupSwap.restart()
        else if (drawerOpen) win.loadDrawer()
        else drawer.source = ""
    }
    function loadDrawer() {
        if (drawerOpen && !drawer.item) drawer.setSource("TacticalIsland.qml", { bar: win, keyboardOpened: drawerKeyboardOpened })
    }
    Timer { id: popupSwap; interval: 80; onTriggered: { win.loadDrawer(); win._loadBento() } }

    // Bento Control Center: one open view per bar ("" = closed | home | wifi | bt | audio)
    property string bentoView: ""
    property bool bentoKeyboardOpened: false
    property real bentoAnchorX: width - 230                 // the opener's centre x in bar coords
    property real bentoAnchorW: 48                          // the opener island's width
    property var bentoOpener: null                          // the module Bento grows out of (keyboard / IPC opens too)
    property var bentoHost: null                            // its island (Module.hostInfo) at open time
    property var drawerHost: null                           // the clock island the media drawer grows out of
    property var drawerOpener: null                         // the clock module (keyboard / IPC opens grow out of it too)
    // QA hook: read by the external Bento QA harness (scratchpad QA copies), not by the shell. Keep.
    readonly property var bentoPanel: bentoLoader.item
    readonly property alias popouts: barPopouts
    function syncBentoHost() {
        if (!bentoOpener || !bentoOpener.hostInfo) return
        bentoHost = bentoOpener.hostInfo()
        if (bentoHost) bentoAnchorX = bentoHost.mid
    }
    function openBento(view) { if (!bentoView) syncBentoHost(); bentoView = BentoLogic.normalizeView(view) || "home" }
    function toggleBento(view) {
        const next = BentoLogic.toggleView(bentoView, view)
        if (next === "" && bentoPanel && !Theme.reducedMotion) bentoPanel.requestClose()
        else bentoView = next
    }
    Loader { id: bentoLoader; onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: bento panel failed to load"); win.bentoView = "" } }
    onBentoViewChanged: {
        const hadDrawer = drawerOpen
        const hadKeys = keyMode
        if (bentoView && !bentoLoader.item) bentoKeyboardOpened = hadKeys
        if (bentoView) { drawerOpen = false; Ui.islandPopup = ""; Ui.barKeys = ""; barPopouts.close() }   // one popup per bar; the popup takes the keys
        // load a turn later: a drawer closing in this same tick tears its focus grab down after ours starts,
        // and Hyprland then clears ours too (the panel would close the instant it opened)
        if (bentoView && !bentoLoader.item) { if (hadDrawer || hadKeys) popupSwap.restart(); else Qt.callLater(win._loadBento) }
        else if (!bentoView) bentoLoader.source = ""
    }
    function _loadBento() { if (bentoView && !bentoLoader.item) bentoLoader.setSource("BentoControlCenter.qml", { bar: win, keyboardOpened: bentoKeyboardOpened }) }

    signal settingsRequested()
    onSettingsRequested: Ui.settingsOpen = !Ui.settingsOpen

    visible: ShellState.barGeometryReady && activeBar
    anchors {
        top: !isBottom
        bottom: isBottom
        left: true
        right: true
    }
    readonly property real barSurfaceH: isRuler ? (frameMode === "fused" ? frameRim : barH) : Math.max(barExtent, barH + Math.max(notchDepth, maxNotchDepth) + (attach === "flush" ? 0 : inset) + dragNotchExtra) + 4 + (Ui.editMode ? 36 : 0)
    readonly property real popoutStageH: (!isRuler && !Ui.editMode) ? Math.min(560, Math.max(360, (screen ? screen.height : 1080) - barSurfaceH - 24)) : 0
    implicitHeight: barSurfaceH + popoutStageH
    exclusionMode: reservesEdge ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: reservesEdge ? ShellState.barExclusiveExtent(barId, outputName) : 0
    color: "transparent"
    WlrLayershell.namespace: isBottom ? "chameleon-bottom-bar" : "chameleon-bar"
    WlrLayershell.layer: WlrLayer.Top
    // Explicit keyboard mode. The focus grab releases on outside click and popup handoff.
    readonly property bool keyMode: activeBar && Ui.barKeys !== "" && Ui.barKeys === outputName + (isBottom ? "/bottom" : "")
    property bool keyboardGrabArmed: false
    property var keyboardShelfOwner: null
    WlrLayershell.keyboardFocus: keyMode ? WlrKeyboardFocus.Exclusive : (barPopouts.pinned ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)
    onKeyModeChanged: {
        keyboardGrabArmed = false
        if (keyMode) {
            keyboardArm.restart()
            Qt.callLater(win.focusFirstModule)
        } else keyboardArm.stop()
    }
    Timer { id: keyboardArm; interval: 100; onTriggered: win.keyboardGrabArmed = win.keyMode }
    onKeyboardShelfOwnerChanged: {
        keyboardGrabArmed = false
        if (keyMode && !keyboardShelfOwner) keyboardArm.restart()
    }
    HyprlandFocusGrab {
        windows: [win]
        active: (win.keyMode && win.keyboardGrabArmed && !win.keyboardShelfOwner) || barPopouts.pinned
        onCleared: { if (win.keyMode) Ui.barKeys = ""; if (barPopouts.pinned) barPopouts.close() }
    }
    function focusFirstModule() {
        const back = Ui.keyReturnItem
        Ui.keyReturnItem = null
        if (back && back.visible && back.Window.window === win) { back.forceActiveFocus(Qt.TabFocusReason); return }   // 3un: back to the opener
        const it = win.contentItem.nextItemInFocusChain(true); if (it) it.forceActiveFocus(Qt.TabFocusReason)
    }
    Shortcut { enabled: win.keyMode; sequence: "Escape"; onActivated: Ui.barKeys = "" }
    Shortcut {
        enabled: win.keyMode && (win.isBottom || BarGeometry.metrics(ShellState.bar("bottom"), true, {}, false).active)
        sequence: "F6"
        onActivated: Ui.barKeys = win.outputName + (win.isBottom ? "" : "/bottom")
    }

    function sectionSlotMids(secName) {
        const list = [], out = []
        collectSlots(sectionItem(secName), list)
        for (let i = 0; i < list.length; i++) {
            const ch = list[i]
            if (!ch.key || ch.width <= 0.5) continue
            const p = ch.mapToItem(null, ch.width / 2, 0)
            out.push({ key: ch.key, mid: screenOriginX + p.x })
        }
        return out
    }
    function syncRectReport() {
        const key = outputName + ":" + barId
        if (!Ui.editMode || !visible) { Ui.reportBarRect(key, null); return }
        const bx = win.single ? singleBox.x : win.stripInset
        const bw = win.single ? singleBox.width : Math.max(200, win.width - win.stripInset * 2)
        const by = win.single ? (screenOriginY + singleBox.y) : (win.isBottom ? screenOriginY + win.height - win.barH - win.rawInset : screenOriginY + win.rawInset)
        const bh = win.single ? singleBox.height : win.barH
        Ui.reportBarRect(key, {
            barId: win.barId, edge: win.edge, x: bx, y: by, w: bw, h: bh,
            bodyX: bx, bodyY: by + (win.single && win.isBottom ? singleBox.topDepth : 0),
            bodyW: bw, bodyH: win.barH, notches: win.notchList,
            slots: { left: sectionSlotMids("left"), center: sectionSlotMids("center"), right: sectionSlotMids("right") }
        })
    }
    onVisibleChanged: Qt.callLater(syncRectReport)
    onWidthChanged: Qt.callLater(syncRectReport)
    onHeightChanged: Qt.callLater(syncRectReport)
    onNotchListChanged: Qt.callLater(syncRectReport)
    Connections {
        target: Ui
        function onEditModeChanged() { if (Ui.editMode) barPopouts.close(); Qt.callLater(win.syncRectReport) }
    }
    Connections {
        target: ShellState
        function onLayoutChanged() { if (Ui.editMode) Qt.callLater(win.syncRectReport) }
    }

    // only the drawn / visible boxes take input; collapsed hover-reveal wings and folded notches stay click-through
    property Region normalMask: Region {
        Region { item: win.isRuler ? rulerBar : null }
        Region { item: !win.isRuler && win.revealMode !== "all" && win.revealTrigger === "edge" ? edgeHotspot : null }
        Region { item: !win.isRuler && win.single ? singleBox : null }
        Region { item: !win.isRuler && !win.single && (win.isSectionPinned("left") || win.revealFrac > 0.05) ? leftBox : null }
        Region { item: !win.isRuler && !win.single && (win.isSectionPinned("center") || win.revealFrac > 0.05) ? centerBox : null }
        Region { item: !win.isRuler && !win.single && (win.isSectionPinned("right") || win.revealFrac > 0.05) ? rightBox : null }
        Region { item: !win.isRuler && barPopouts.reveal > 0 ? barPopouts.hitbox : null }
    }
    mask: Ui.editMode ? null : normalMask

    // Screen-edge hotspot strip when bar reveal trigger === "edge"
    Item {
        id: edgeHotspot
        visible: !win.isRuler && win.revealMode !== "all" && win.revealTrigger === "edge"
        x: 0
        y: win.isBottom ? (win.height - 5) : 0
        width: win.width
        height: 5
        HoverHandler { onHoveredChanged: win.setRevealZoneHover("edge", hovered) }
    }

    // ── edit mode: move a module (keeps its per-module overrides by renaming the override key) ──
    function sectionItem(name) {
        if (win.single) return name === "left" ? secL : name === "center" ? secC : secR
        return name === "left" ? leftBox : name === "center" ? centerBox : rightBox
    }
    function collectSlots(it, out) {
        if (!it || !it.children) return
        for (let i = 0; i < it.children.length; i++) {
            const ch = it.children[i]
            if (ch.isModuleSlot === true) out.push(ch)
            else collectSlots(ch, out)
        }
    }
    function anySlotAt(px, py) {
        for (const n of ["left", "center", "right"]) {
            const list = []
            collectSlots(sectionItem(n), list)
            for (let i = 0; i < list.length; i++) {
                const ch = list[i]
                if (!ch.visible || ch.width <= 0.5) continue
                const p = ch.mapToItem(null, 0, 0)
                if (px >= p.x - 2 && px <= p.x + ch.width + 2 && py >= p.y - 2 && py <= p.y + ch.height + 2) return true
            }
        }
        return false
    }
    function sectionAt(sceneX) {
        let best = "right", bestD = 1e9
        for (const n of ["left", "center", "right"]) {
            const it = sectionItem(n)
            const p = it.mapToItem(null, 0, 0)
            const d = sceneX < p.x ? p.x - sceneX : sceneX > p.x + it.width ? sceneX - p.x - it.width : 0
            if (d < bestD) { bestD = d; best = n }
        }
        return best
    }
    function moveModule(key, from, to, sceneX) {
        const L = ShellState.clone(ShellState.layout)
        const b = L.bars[win.barId]
        const src = (b[from] || []).slice(), dst = from === to ? src : (b[to] || []).slice()
        const i = src.indexOf(key); if (i < 0) return
        src.splice(i, 1)
        const slots = []
        collectSlots(sectionItem(to), slots)
        let idx = 0
        for (let c = 0; c < slots.length; c++) {
            const ch = slots[c]
            if (!ch.key || ch.key === key) continue
            const p = ch.mapToItem(null, ch.width / 2, 0)
            if (p.x < sceneX) idx = dst.indexOf(ch.key) + 1
        }
        dst.splice(Math.min(idx, dst.length), 0, key)
        b[from] = src; b[to] = dst
        const oldK = win.barId + "." + from + "." + key, newK = win.barId + "." + to + "." + key
        if (oldK !== newK && L.moduleOverrides && L.moduleOverrides[oldK]) { L.moduleOverrides[newK] = L.moduleOverrides[oldK]; delete L.moduleOverrides[oldK] }
        ShellState.layout = L
        ShellState.scheduleSave("layout")
        Ui.selected = null
    }
    property string dragKey: ""
    property real dragX: 0
    property real dragY: 0

    function resolveModuleSource(k) { return Catalog.resolveModuleSource(k) }

    component ModuleSlot: BarModuleSlot { barWin: win }

    HoverHandler {
        id: popoutHover
        enabled: !win.isRuler && !Ui.editMode
        onPointChanged: barPopouts.trackPointer(hovered, point.position)
        onHoveredChanged: barPopouts.trackPointer(hovered, point.position)
    }
    BarPopoutStage { id: barPopouts; bar: win; anchors.fill: parent; z: -1 }
    BarRulerOverlay { id: rulerBar; barWin: win }

    // ── islands / frameless / split-module clusters ─────────────────────────────────────────────
    // clear the end chamfer's diagonal, and a pill's rounded end caps (cornerRadius 999 → barH / 2)
    readonly property real pad: {
        const cr = Number(ShellState.barValue(barId, "cornerRadius")) || 0
        const ch = Number(ShellState.barValue(barId, "chamferSize")) || 0
        const pillPad = cr >= 99 ? Math.max(8, Math.round((barH - 24) / 2) + 4) : Math.min(cr, 10)
        return Math.max(8, ch + 4, pillPad)
    }
    readonly property var minW: cfg.minWidths || ({ left: 0, center: 0, right: 0 })
    // CH-A12: in FLOATING frame mode bars keep their gap from the frame rim, so every edge offset adds the bezel width
    readonly property real floatRim: BarGeometry.floatOffset(frameMode, ShellState.bezelWidth, frameRim).x    // side rim (x)
    readonly property real floatRimY: BarGeometry.floatOffset(frameMode, ShellState.bezelWidth, frameRim).y   // this edge's rim (y, FR-02)
    readonly property real stripInset: BarGeometry.stripInset(frameMode, bezelMerged, ShellState.bezelBarX, inset, floatRim)
    readonly property var _cL: Ui.cornerSizes[outputName + ":" + (isBottom ? "bl" : "tl")] || null
    readonly property var _cR: Ui.cornerSizes[outputName + ":" + (isBottom ? "br" : "tr")] || null
    readonly property real cornerClearL: (_cL && _cL.w > 0) ? (_cL.w + islandGap) : 0
    readonly property real cornerClearR: (_cR && _cR.w > 0) ? (_cR.w + islandGap) : 0
    SectionStrip { id: leftBox; barWin: win; name: "left"; x: Math.max(win.stripInset, win.cornerClearL) }
    SectionStrip { id: centerBox; barWin: win; name: "center"; x: BarGeometry.centerX(win.width, width, leftBox.visible ? leftBox.x + leftBox.width : Math.max(win.stripInset, win.cornerClearL), rightBox.visible ? rightBox.x : (win.width - Math.max(win.stripInset, win.cornerClearR)), win.islandGap) }
    SectionStrip { id: rightBox; barWin: win; name: "right"; x: Math.round(win.width - Math.max(win.stripInset, win.cornerClearR) - width) }

    AdaptiveContainer {
        id: singleBox
        chassisProfile: win.shape === "pill" ? "inherit" : "island"
        readonly property bool dockedEdge: win.attach === "flush"
        visible: win.single
        edge: win.edge
        barId: win.barId
        readonly property real baseX: win.bezelMerged ? win.stripInset : ((win.shape === "full" && dockedEdge) ? 0 : win.inset) + win.floatRim
        readonly property real baseEndX: win.width - baseX
        x: Math.max(baseX, win.cornerClearL)
        height: win.barH + win.notchDepth
        y: win.frameMode === "tabs" ? (win.isBottom ? win.height - height - win.frameRim : win.frameRim)
            : win.isBottom ? (win.height - height - (dockedEdge ? 0 : win.inset) - win.floatRimY)
            : (dockedEdge ? 0 : win.inset) + win.floatRimY
        width: Math.max(120, Math.min(baseEndX, win.width - win.cornerClearR) - x)
        notches: win.notchList
        surfaceEffect: win.dotEnabled && visible ? singleDots : null
        Component {
            id: singleDots
            BarDotVisualizer { bar: win; chassis: singleBox; onBezel: win.bezelMerged }
        }
        prismRim: win.prismRimOn
        prismBevel: win.prismRimOn
        glassRefract: win.prismRimOn && singleBox.fillMode === "glass"
        refractScreen: win.screen
        prismGlint: win.glintValue
        prismWindowOrigin: win.windowOrigin
        FrameTabReporter {     // TABS: the whole single bar (pill / notch / full) is one tab
            barKey: win.outputName + ":" + win.barId; partId: "single"; restDepth: Math.max(win.tabBase, win.barH)
            active: win.frameMode === "tabs" && singleBox.visible; x0: singleBox.x; x1: singleBox.x + singleBox.width
        }
        corners: dockedEdge ? win.flatEdgeCorners : null
        radius: (win.shape === "full" && dockedEdge) ? 0 : inh("cornerRadius", 8)
        fillMode: win.bezelMerged ? "none" : inh("fill", "solid"); textFloor: win.bezelMerged ? 0 : 0.5
        borderMode: win.bezelMerged ? "none" : (win.isBottom && win.barMode === "dock") ? inh("border", "double-bevel") : inh("border", "hairline")

        HoverHandler {
            enabled: win.revealMode !== "all" && win.revealTrigger === "pinned"
            onHoveredChanged: win.setRevealZoneHover("single", hovered)
        }
        NotchMotionHost { id: notchMotionHost; bar: win; hostBox: singleBox }

        Item { id: singleBody; y: 0; width: singleBox.width; height: win.barH }
        BarSection {
            barWin: win; parent: singleBody
            id: secL; name: "left"; inSingleBar: true; x: win.pad; height: win.barH
            readonly property bool pinned: win.isSectionPinned("left")
            visible: pinned || win.revealFrac > 0.01
            opacity: pinned ? 1.0 : win.revealFrac
            transform: Translate {
                x: (!secL.pinned && win.revealMode !== "all") ? ((win.revealOrigin === "edge" ? -28 : 24) * (1.0 - win.revealFrac)) : 0
                y: (!secL.pinned && win.revealMode !== "all" && win.revealOrigin === "slide-y") ? ((win.isBottom ? 16 : -16) * (1.0 - win.revealFrac)) : 0
            }
        }
        BarSection {
            barWin: win; parent: singleBody
            id: secC; name: "center"; inSingleBar: true; x: win.notchDepth > 0 ? Math.round((singleBox.width - width) / 2) : BarGeometry.centerX(singleBox.width, width, secL.visible ? secL.x + secL.width : 0, secR.visible ? secR.x : singleBox.width, win.pad); height: win.barH
            y: visible ? BarGeometry.centerSeat(win.notchList, win.bezelMerged ? ShellState.barNotches(win.barId) : win.notchList,
                                                win.nmModules, singleBox.width, width, win.isBottom) : 0
            readonly property bool pinned: win.isSectionPinned("center")
            visible: pinned || win.revealFrac > 0.01
            opacity: pinned ? 1.0 : win.revealFrac
        }
        BarSection {
            barWin: win; parent: singleBody
            id: secR; name: "right"; inSingleBar: true; x: Math.round(singleBox.width - width - win.pad); height: win.barH
            readonly property bool pinned: win.isSectionPinned("right")
            visible: pinned || win.revealFrac > 0.01
            opacity: pinned ? 1.0 : win.revealFrac
            transform: Translate {
                x: (!secR.pinned && win.revealMode !== "all") ? ((win.revealOrigin === "edge" ? 28 : -24) * (1.0 - win.revealFrac)) : 0
                y: (!secR.pinned && win.revealMode !== "all" && win.revealOrigin === "slide-y") ? ((win.isBottom ? 16 : -16) * (1.0 - win.revealFrac)) : 0
            }
        }

        // modules placed inside notch tabs (inverted upward automatically on bottom edge; gated on live depth)
        Repeater {
            model: win.notchList.length
            Item {
                id: tabWrap
                required property int index
                readonly property var bayData: (index >= 0 && index < win.notchList.length) ? win.notchList[index] : ({})
                readonly property var keys: {
                    const out = []
                    const mods = tabWrap.bayData && tabWrap.bayData.modules
                    const base = mods ? Array.from(mods) : []
                    for (const k of base) if (out.indexOf(k) < 0) out.push(k)
                    if (index === 0) {
                        for (const k of win.nmModules) if (out.indexOf(k) < 0) out.push(k)
                    }
                    return out
                }
                readonly property real liveD: Number(tabWrap.bayData && tabWrap.bayData.depth) || 0
                // one clamp for top and bottom: content stays inside the sloped shoulder and below the bay depth
                readonly property var fitData: NotchFit.content(tabWrap.bayData || ({}), singleBox.width, win.barH,
                                                                 tabRow.implicitWidth, 22, win.isBottom)
                // Whole modules only. Measurements and the fitted list are imperative so a delegate's width can
                // never re-enter the model that created it (the DelegateModel index loop).
                property var widths: ({})
                property var pendingWidths: ({})
                property bool widthFlushQueued: false
                property bool refitQueued: false
                property var shownKeys: []
                property int hiddenCount: 0
                readonly property var hiddenKeys: keys.slice(shownKeys.length)
                readonly property int gap: fitData.compact ? 6 : 10
                readonly property real innerW: fitData.innerWidth
                function noteWidth(k, w) {
                    if (!k || w <= 0 || widths[k] === w || pendingWidths[k] === w) return
                    const p = Object.assign({}, pendingWidths); p[k] = w; pendingWidths = p
                    if (!widthFlushQueued) { widthFlushQueued = true; Qt.callLater(tabWrap.flushWidths) }
                }
                function flushWidths() {
                    widthFlushQueued = false
                    if (Object.keys(pendingWidths).length === 0) return
                    widths = Object.assign({}, widths, pendingWidths)
                    pendingWidths = ({})
                    if (!refitQueued) { refitQueued = true; Qt.callLater(tabWrap.refit) }
                }
                function refit() {
                    refitQueued = false
                    const first = NotchFit.fittedKeys(keys, widths, innerW, gap, 0, 44)
                    const over = first.length < keys.length
                    // reserve the interactive +N badge width (26px) plus the row gap so it never lands on the last module
                    const next = over ? NotchFit.fittedKeys(keys, widths, innerW, gap, 26 + gap, 44) : first
                    const same = next.length === shownKeys.length && next.every((k, i) => shownKeys[i] === k)
                    if (!same) shownKeys = next
                    if (hiddenCount !== keys.length - next.length) hiddenCount = keys.length - next.length
                }
                onKeysChanged: refit()
                onInnerWChanged: refit()
                onGapChanged: refit()
                Component.onCompleted: refit()
                parent: singleBox
                visible: keys.length > 0 && fitData.visible
                clip: true
                x: fitData.x
                y: fitData.y
                width: fitData.width
                height: fitData.height
                opacity: Math.min(1, Math.max(0, (liveD - 12) / 10))
                Keys.onShortcutOverride: event => {
                    if (event.key === Qt.Key_Escape && notchMotionHost.handlesEscape(tabWrap.index)) event.accepted = true
                }
                Keys.onEscapePressed: event => event.accepted = notchMotionHost.closeFromKeyboard(tabWrap.index)
                Rectangle {
                    visible: tabWrap.liveD >= 24 && tabWrap.fitData.innerWidth > 16
                    x: Math.round((parent.width - width) / 2)
                    y: win.isBottom ? parent.height - 1 : 0
                    width: Math.max(12, Math.min(tabWrap.fitData.innerWidth - 8, tabRow.implicitWidth + 12))
                    height: 1; color: Theme.hairline; opacity: 0.45
                }
                Row {
                    id: tabRow
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: tabWrap.gap
                    onImplicitWidthChanged: if (implicitWidth > 0) notchMotionHost.noteContentWidth(tabWrap.index, implicitWidth)
                    Repeater {
                        model: tabWrap.visible ? tabWrap.shownKeys : []
                        ModuleSlot {
                            required property string modelData
                            key: modelData; section: "notch" + tabWrap.index
                            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                            onImplicitWidthChanged: if (implicitWidth > 0) tabWrap.noteWidth(modelData, implicitWidth)
                        }
                    }
                    OverflowBadge {
                        barWin: win
                        hiddenKeys: tabWrap.hiddenKeys
                        sectionPrefix: "notch" + tabWrap.index
                        enabledTrigger: !Ui.editMode
                        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    }
                }
            }
        }
    }

    // publishes the live (animated) bays to this screen's bezel plate; see plateBays above
    FrameNotchReporter {
        barKey: win.outputName + ":" + win.barId
        bays: win.plateBays
        active: win.plateBays.length > 0
    }
}
