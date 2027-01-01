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
import "./bar/SideFit.js" as SideFit
import "./bar/BarKeys.js" as BarKeys
import "./bar/ModuleCatalog.js" as Catalog
import "./bar/SingleBarBand.js" as SingleBarBand
import qs.modules.bar   // registers the folder so modules loaded by URL find BarLabel / Module
import qs.modules.island

// DynamicBar — dual-edge parametric bar ("top" or "bottom") in any topology:
//   top:    islands | frameless | pill | notch | full  (+ floating / flush / center-flush + per-module split)
//   bottom: off (unmapped) | ruler (22px whisper calibration strip) | islands | dock | notched (upward mirrored notches)
PanelWindow {
    id: win
    BarDotState { id: dotState; bar: win }
    readonly property alias dotSettings: dotState.dotSettings
    readonly property alias dotListening: dotState.dotListening
    readonly property alias dotPlaying: dotState.dotPlaying
    readonly property alias dotEnabled: dotState.dotEnabled
    readonly property alias dotPointer: dotState.dotPointer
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
    readonly property real frameReach: frameMode === "none" ? 0 : bezelMerged && BarGeometry.isWings(cfg, barId) ? ShellState.wingDepth(barId) : BarGeometry.tabReach(cfg, barId, frameMode, ShellState.bezelCfg, ShellState.layout.moduleOverrides || {}, activeProfile)
    readonly property var barMetrics: BarGeometry.metrics(cfg, isBottom, activeProfile, bezelMerged)
    readonly property bool isRuler: barMetrics.ruler
    readonly property bool outputBarEnabled: { const sp = (ShellState.layout.screenProfiles || {})[outputName] || {}; return sp.barEnabled !== false && sp.enabled !== false }
    readonly property bool activeBar: outputBarEnabled
        && ((cfg.enabled !== false && (!isBottom || (cfg.mode || "off") !== "off")) || dragTargetsHere)
    readonly property string shape: barMetrics.shape
    readonly property bool isCutout: barMetrics.cutout === true
    readonly property bool isPillOnly: barMetrics.pillOnly === true
    readonly property bool pillMode: barMetrics.pillMode === true
    readonly property alias pillHost: dynPill
    readonly property string barMode: barMetrics.mode
    readonly property bool roundEnds: BarGeometry.roundEnds(shape, ShellState.geometry, barId)
    readonly property string attach: barMetrics.attach
    readonly property bool centerFlush: attach === "center-flush"
    readonly property bool single: barMetrics.single
    readonly property real rawInset: barMetrics.inset
    readonly property real inset: bezelMerged ? ShellState.bezelWidth + 12 : (attach === "flush" ? 0 : rawInset)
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
    // Focus (Do Not Disturb, the hub's Focus tile, or a double-click on the prism) folds the top bar's sides into the centre
    readonly property bool focusOn: NotificationService.dnd && barId === "top" && !isBottom && ShellState.barValue(barId, "focusFold") !== false
    property real focusFrac: focusOn ? 1 : 0
    Behavior on focusFrac { NumberAnimation { duration: Theme.animMs(360); easing.type: Easing.InOutCubic } }
    // day ribbon (geometry "dayRibbon"): the fraction of today gone, ticked once a minute while it shows
    readonly property bool dayRibbonOn: ShellState.barValue(barId, "dayRibbon") === true && !isRuler && shape !== "frameless" && visible
    property real dayFrac: 0
    Timer { running: win.dayRibbonOn; repeat: true; triggeredOnStart: true; interval: 60000
            onTriggered: {   // midnight to midnight, so 23 h / 25 h daylight-saving days still line up with the hour ticks
                const d = ChronoService.zoned(new Date()), a = new Date(d.getFullYear(), d.getMonth(), d.getDate()), b = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1)
                win.dayFrac = (d - a) / Math.max(1, b - a) } }
    readonly property bool anyPanelOpen: bentoView !== ""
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
    readonly property bool reservesEdge: ShellState.loaded && ShellState.barGeometryReady && activeBar && cfg.exclusiveZone !== false && !bezelMerged && !away.hides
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

    function isSectionPinned(sec) { return BarGeometry.sectionPinned(revealMode, sec) }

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
    function bayHasOpenOverlay(index) {
        if (_openExpanders["overflow:notch" + index]) return true
        const modPrefix = barId + ".notch" + index + "."
        for (const k in _openExpanders) if (k.indexOf(modPrefix) === 0) return true
        return false
    }

    property var _revealHoverZones: ({})
    readonly property bool revealHovered: Object.keys(_revealHoverZones).length > 0
    property bool revealHoverOpen: false
    property bool revealPinned: false
    property bool revealEventPeek: false
    property bool herdrOpen: false
    property bool herdrPinned: false       // a pinned Herdr drawer beats hover popouts (HerdrModule writes it)
    readonly property bool revealActive: revealMode === "all" || away.called || keyMode || revealHoverOpen || revealPinned || revealEventPeek
                                      || anyExpanderOpen || barPopouts.open || barPopouts.reveal > 0 || herdrOpen
                                      || (Ui.previewBarReveal && (!Ui.previewRevealBarId || Ui.previewRevealBarId === barId)) || Ui.editMode
                                      || bentoView !== ""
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
        if (!_motionReady || !ContextProfile.allows(kind, "")) return
        if (revealMode !== "all" && revealEvents.indexOf(kind) >= 0) {
            revealEventPeek = true
            revealPeekTimer.restart()
        }
    }
    Connections {
        target: NotificationService; enabled: win.revealMode !== "all"
        function onUnreadCountChanged() { if (NotificationService.notifications[0]?.toastActive) win.triggerBarEvent("notifications") }
    }
    Connections {
        target: AudioService; enabled: win.revealMode !== "all"
        function onVolumeChanged() { win.triggerBarEvent("volume") }
        function onMutedChanged() { win.triggerBarEvent("volume") }
    }
    Connections {
        target: Hyprland; enabled: win.revealMode !== "all"
        function onFocusedWorkspaceChanged() { win.triggerBarEvent("workspace") }
    }
    Connections {
        target: Mpris.players; enabled: win.revealMode !== "all"
        function onValuesChanged() { win.triggerBarEvent("music") }
    }

    // effective bays without ticker growth keep docked notch modules anchored above/clear of NotchTicker
    readonly property var motionNotchList: baseNotches.length === 0 ? []
        : (dragTargetsHere || Ui.editMode ? baseNotches : baseNotches.map((n, i) =>
            NotchFit.effectiveBay(n, notchMotionHost.progressOf(i), nmBehavior, nmExtDepth, nmExtWidth, notchMotionHost.contentWidthOf(i), null)))
    // effective (animated) bays come from NotchFit.effectiveBay so each notch can auto-hide or expand independently; edit mode
    readonly property var notchList: baseNotches.length === 0 ? []   // draws the saved size: the editor's handles edit it 1:1
        : (dragTargetsHere || Ui.editMode ? baseNotches : baseNotches.map((n, i) =>
            NotchFit.effectiveBay(n, notchMotionHost.progressOf(i), nmBehavior, nmExtDepth, nmExtWidth, notchMotionHost.contentWidthOf(i), notchMotionHost.tickFor(i))))
    // FR-07: fused plate cuts the same bays the bar draws, but only while per-bay motion or edit drag changes their shape.
    readonly property var plateBays: (frameMode === "fused" && (notchMotionHost.anyDynamic || dragTargetsHere || notchMotionHost.reshaping))
        ? NotchFit.plateBays(notchList, isBottom ? "" : "bottom") : []
    readonly property real notchDepth: notchList.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0)
    readonly property real maxNotchDepth: baseNotches.reduce((m, n, i) => {
        const baseD = Number(n.depth) || 0, beh = n.behavior || nmBehavior
        const openD = Math.max(baseD, beh === "extend" ? baseD + (n.extendDepth !== undefined ? Number(n.extendDepth) : nmExtDepth) : 0, Array.isArray(n.modules) && n.modules.length > 0 && beh === "fold-in" ? Math.max(baseD, 32) : 0)
        return Math.max(m, openD + (i === 0 && notchMotionHost.tickerArmed ? notchMotionHost.tickerDepth : 0))
    }, 0)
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
        return (ShellState.layout.moduleOverrides || {})[Catalog.keyOf(win.barId, section, key)] || {}
    }
    function isModSplit(section, key) {
        const ov = modOv(section, key)
        return BarGeometry.ownsIsland(ov)
    }

    // Bento Control Center: one open view per bar ("" = closed | home | wifi | bt | audio)
    property string bentoView: ""
    property bool bentoKeyboardOpened: false
    property real bentoAnchorX: width - 230                 // the opener's centre x in bar coords
    property var bentoOpener: null                          // the module Bento grows out of (keyboard / IPC opens too)
    property var bentoHost: null                            // its island (Module.hostInfo) at open time
    // QA hook: read by the external Bento QA harness (scratchpad QA copies), not by the shell. Keep.
    readonly property var bentoPanel: bentoHostLoader.panel
    BarBentoHost { id: bentoHostLoader; bar: win }          // loader + open/toggle hand-off (modules/bar)
    readonly property alias popouts: barPopouts; readonly property alias ink: inkMount; readonly property alias centerSeat: seat
    readonly property var wingBoxes: ({ left: leftBox, center: centerBox, right: rightBox }); readonly property Item chassis: single ? singleBox : null   // the bar's surface: the popout seam paints on it, under the modules
    function syncBentoHost() {
        if (win.pillMode && dynPill.visible) {
            bentoHost = dynPill.hostInfo()
            if (bentoHost) bentoAnchorX = bentoHost.mid
            return
        }
        if (!bentoOpener || !bentoOpener.hostInfo) return
        bentoHost = bentoOpener.hostInfo()
        if (bentoHost) bentoAnchorX = bentoHost.mid
    }
    function openBento(view) { bentoHostLoader.open(view) }
    function toggleBento(view) { bentoHostLoader.toggle(view) }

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
    exclusiveZone: reservesEdge ? ShellState.barExclusiveExtent(barId, outputName) : -1     // -1, never 0: a zone puts the mode back to Normal, and then other strips move this bar
    color: "transparent"
    WlrLayershell.namespace: isBottom ? "chameleon-bottom-bar" : "chameleon-bar"
    WlrLayershell.layer: WlrLayer.Top
    readonly property string keyTarget: BarKeys.target(outputName, isBottom ? "bottom" : "top")
    readonly property bool keyMode: activeBar && Ui.barKeys !== "" && Ui.barKeys === keyTarget
    property bool keyboardGrabArmed: false
    property var keyboardShelfOwner: null
    // Outside clicks and popup handoffs end the focus grab. The games panel (you type to find a game) takes the keyboard at once, which ends any grab already there and would close it: arm the grab after, as in keyMode
    readonly property bool typeMode: barPopouts.pinned && barPopouts.current === "games"; property bool typeGrabArmed: false; onTypeModeChanged: typeGrabArmed = false
    Timer { interval: 100; running: win.typeMode && !win.typeGrabArmed; onTriggered: win.typeGrabArmed = true }
    WlrLayershell.keyboardFocus: keyMode || typeMode ? WlrKeyboardFocus.Exclusive : (barPopouts.pinned ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None)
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
        active: (win.keyMode && win.keyboardGrabArmed && !win.keyboardShelfOwner) || (barPopouts.pinned && barPopouts.current !== "" && (barPopouts.current !== "games" || win.typeGrabArmed))
        onCleared: { if (win.keyMode) Ui.barKeys = ""; if (barPopouts.pinned) barPopouts.close() }
    }
    function focusFirstModule() {
        const back = Ui.keyReturnItem
        Ui.keyReturnItem = null
        if (back && back.visible && back.Window.window === win.contentItem.Window.window) { back.forceActiveFocus(Qt.TabFocusReason); return }   // 3un: back to the opener
        const it = win.contentItem.nextItemInFocusChain(true); if (it) it.forceActiveFocus(Qt.TabFocusReason)
    }
    Shortcut { enabled: win.keyMode; sequence: "Escape"; onActivated: Ui.barKeys = "" }
    // chameleon-89x: F6 / Shift+F6 rotate through this output's bars, rails included (modules/bar/BarKeys.js)
    function keyRing() {
        const bm = BarGeometry.metrics(ShellState.bar("bottom"), true, {}, false)
        return BarKeys.ring(outputName, { top: activeBar && !isRuler, bottom: bm.active && !bm.ruler,
                                          left: BarKeys.railActive(ShellState.bar("left")), right: BarKeys.railActive(ShellState.bar("right")) })
    }
    Shortcut { enabled: win.keyMode; sequence: "F6"; onActivated: Ui.barKeys = BarKeys.step(win.keyTarget, win.keyRing(), 1) }
    Shortcut { enabled: win.keyMode; sequence: "Shift+F6"; onActivated: Ui.barKeys = BarKeys.step(win.keyTarget, win.keyRing(), -1) }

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
    onNotchListChanged: Qt.callLater(syncRectReport); readonly property bool dragInAir: Ui.drag !== null; onDragInAirChanged: if (dragInAir) syncRectReport()   // slots may have settled after the last edit's report
    Connections {
        target: Ui
        function onEditModeChanged() {
            if (Ui.editMode) { barPopouts.close(); win.bentoView = ""; if (win.keyMode) Ui.barKeys = ""; if (Ui.islandPopup) Ui.islandPopup = "" }
            Qt.callLater(win.syncRectReport)
        }
    }
    Connections {
        target: ShellState
        function onLayoutChanged() { if (Ui.editMode) Qt.callLater(win.syncRectReport) }
    }

    // only the drawn / visible boxes take input; collapsed hover-reveal wings and folded notches stay click-through
    property Region normalMask: Region {
        Region { item: win.isRuler ? rulerBar : null }
        Region { item: !win.isRuler && win.revealMode !== "all" && win.revealTrigger === "edge" ? edgeHotspot : null }
        Region { item: !win.isRuler && win.single ? singleBox : null; Region { item: notchMotionHost.activity.leftOf; intersection: Intersection.Subtract } Region { item: notchMotionHost.activity.rightOf; intersection: Intersection.Subtract } }
        Region { item: !win.isRuler && win.pillMode && dynPill.visible ? dynPill : null }
        Region { item: !win.isRuler && !win.single && !win.isPillOnly && win.focusFrac < 0.95 && (win.isSectionPinned("left") || win.revealFrac > 0.05) ? leftBox : null }
        Region { item: !win.isRuler && !win.single && !win.isPillOnly && (win.isSectionPinned("center") || win.revealFrac > 0.05) ? centerBox : null }
        Region { item: !win.isRuler && !win.single && !win.isPillOnly && win.focusFrac < 0.95 && (win.isSectionPinned("right") || win.revealFrac > 0.05) ? rightBox : null }
        Region { item: !win.isRuler && barPopouts.reveal > 0 ? barPopouts.hitbox : null }
        Region { item: win.focusFrac > 0.5 ? centerBox.focusTag : null }
    }
    // edit mode: the whole bar takes drops, except over the corner pods (they sit under it; their own clicks open the corner toolbar)
    property Region editMask: Region {
        width: win.width; height: win.height
        Region { intersection: Intersection.Subtract; width: win._cL ? win._cL.w : 0; height: win._cL ? win._cL.h : 0; y: win.isBottom ? win.height - height : 0 }
        Region { intersection: Intersection.Subtract; width: win._cR ? win._cR.w : 0; height: win._cR ? win._cR.h : 0; x: win.width - width; y: win.isBottom ? win.height - height : 0 }
    }
    mask: Ui.editMode ? editMask : away.still ? normalMask : away.mask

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
        if (win.pillMode && name === "center") return dynPill.centerSection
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
        if (win.single && singleBox.visible && typeof notchTabRepeater !== "undefined") {
            for (let i = 0; i < notchTabRepeater.count; i++) {
                const tab = notchTabRepeater.itemAt(i)
                if (!tab || !tab.visible || !tab.enabled || !tab.shownKeys || tab.shownKeys.length === 0) continue
                const tp = tab.mapToItem(null, 0, 0)
                if (px >= tp.x - 2 && px <= tp.x + tab.width + 2 && py >= tp.y - 2 && py <= tp.y + tab.height + 2) return true
                const list = []
                collectSlots(tab, list)
                for (let j = 0; j < list.length; j++) {
                    const ch = list[j]
                    if (!ch.visible || ch.width <= 0.5) continue
                    const p = ch.mapToItem(null, 0, 0)
                    if (px >= p.x - 2 && px <= p.x + ch.width + 2 && py >= p.y - 2 && py <= p.y + ch.height + 2) return true
                }
            }
        }
        return false
    }
    property string dragKey: ""; property real dragX: 0; property real dragY: 0

    function resolveModuleSource(k) { return Catalog.resolveModuleSource(k) }

    component ModuleSlot: BarModuleSlot { barWin: win }

    HoverHandler {
        id: popoutHover
        enabled: !win.isRuler && !Ui.editMode
        onPointChanged: if (away.still) barPopouts.trackPointer(hovered, point.position)
        onHoveredChanged: barPopouts.trackPointer(hovered && away.still, point.position)
    }
    BarPopoutStage { id: barPopouts; bar: win; anchors.fill: parent; z: -1 }     BarAway { id: away; bar: win; held: win.revealActive || win.dragInAir || win.dragTargetsHere; span: win.barSurfaceH + Shadows.room; rim: win.floatRimY + (win.attach === "flush" ? 0 : win.rawInset); corner0: win.cornerClearL; corner1: win.cornerClearR }
    BarRulerOverlay { id: rulerBar; barWin: win }
    BarWheel { bar: win } InklineMount { id: inkMount; bar: win } CenterSeat { id: seat; bar: win }   // wheel over an empty stretch: brightness (left half) / volume (right half)
    PointerInkLayer { x: 0; y: win.isBottom ? win.height - win.barSurfaceH : 0; width: win.width; height: win.barSurfaceH; z: 55; barMode: true; active: win.visible && !win.isRuler && !Ui.editMode }

    // ── islands / frameless / split-module clusters ─────────────────────────────────────────────
    // clear the end chamfer's diagonal, and a pill's rounded end caps (cornerRadius 999 → barH / 2)
    readonly property real pad: {
        const cr = roundEnds ? 999 : Number(ShellState.barValue(barId, "cornerRadius")) || 0
        const ch = Number(ShellState.barValue(barId, "chamferSize")) || 0
        const pillPad = cr >= 99 ? Math.max(8, Math.round((barH - 24) / 2) + 4) : Math.min(cr, 10)
        return Math.max(8, ch + 4, pillPad)
    }
    readonly property var minW: cfg.minWidths || ({ left: 0, center: 0, right: 0 })
    // CH-A12: in FLOATING frame mode bars keep their gap from the frame rim, so every edge offset adds the bezel width
    readonly property real floatRim: BarGeometry.floatOffset(frameMode, Math.max(ShellState.bezelLeft, ShellState.bezelRight), frameRim).x    // side rim (x)
    readonly property real floatRimY: BarGeometry.floatOffset(frameMode, ShellState.bezelWidth, frameRim).y   // this edge's rim (y, FR-02)
    readonly property real stripInset: bezelMerged && BarGeometry.isWings(cfg, barId) ? 0 : BarGeometry.stripInset(frameMode, bezelMerged, frameMode === "tabs" ? Math.max(ShellState.bezelLeft, ShellState.bezelRight) + 2 : ShellState.bezelBarX, inset, floatRim)
    readonly property var _cL: Ui.cornerSizes[outputName + ":" + (isBottom ? "bl" : "tl")] || null; readonly property var _cR: Ui.cornerSizes[outputName + ":" + (isBottom ? "br" : "tr")] || null
    readonly property real cornerClearL: (_cL && _cL.w > 0) ? (_cL.w + islandGap) : 0; readonly property real cornerClearR: (_cR && _cR.w > 0) ? (_cR.w + islandGap) : 0
    // sides that can't fit beside the centre move modules from their inner end behind a +N badge (SideFit.js)
    readonly property var sideFit: Ui.editMode ? ({ left: -1, right: -1 }) : single
        ? SideFit.budgets(singleBox.width - pad * 2 - (win.isCutout ? prismPill.seatW(win.centerPill) + 24 + pad * 2 : (secC.width > 0 ? secC.width + pad * 2 : pad)), secL.fullW, secR.fullW, notchDepth > 0)
        : SideFit.budgets(width - Math.max(stripInset, cornerClearL) - Math.max(stripInset, cornerClearR) - (centerBox.visible ? centerBox.width + islandGap * 2 : islandGap),
                          leftBox.visible ? leftBox.need : 0, rightBox.visible ? rightBox.need : 0, false)

    readonly property bool prismCenter: prismPill.center   // chameleon-66b prism hook: rules live in bar/PrismPillHost.qml
    readonly property bool prismPillOn: prismPill.on
    readonly property Item centerPill: prismPill.item ? prismPill.item : (dynPill.visible ? dynPill : null)
    function singleBarBand() { return SingleBarBand.of(win, singleBox, [secL, win.isCutout ? null : secC, secR, win.centerPill]) }
    DynamicPillHost { id: dynPill; bar: win; active: win.pillMode && win.activeBar && !win.prismPillOn; visible: win.pillMode && !win.isRuler && !win.prismPillOn; z: 5 }
    PrismPillHost { id: prismPill; barWin: win }
    BarShadows { part: "bar"; barWin: win }
    SectionStrip { id: leftBox; barWin: win; name: "left"; x: Math.max(win.stripInset, win.cornerClearL) }
    SectionStrip { id: centerBox; barWin: win; name: "center"; x: BarGeometry.centerX(win.width, width, leftBox.visible ? leftBox.x + leftBox.width : Math.max(win.stripInset, win.cornerClearL), rightBox.visible ? rightBox.x : (win.width - Math.max(win.stripInset, win.cornerClearR)), win.islandGap) }
    SectionStrip { id: rightBox; barWin: win; name: "right"; x: Math.round(win.width - Math.max(win.stripInset, win.cornerClearR) - width) }

    AdaptiveContainer {
        id: singleBox; casts: true; onBar: true
        chassisProfile: (win.shape === "pill" || Number(inh("cornerRadius", 8)) >= 99) ? "inherit" : "island"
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
        surfaceEffect: win.dotListening && visible ? singleDots : null
        surfaceUnder: win.dayRibbonOn && visible ? singleRibbon : null
        Component { id: singleRibbon; DayRibbon { bar: win; chassis: singleBox } }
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
        corners: dockedEdge ? win.flatEdgeCorners : inh("corners", null)   // geometry bars.<id>.corners: per-corner { radius, chamfer }
        stepKey: win.outputName + ":" + win.barId; stepFirst: !win.isCutout; stepQuiet: barPopouts.open || win.bentoView !== ""
        stepGroups: [secL, secC, secR].map(s => ({ c: s.x + s.width / 2, w: s.visible ? s.width : 0 }))
        cutout: win.isCutout && win.centerPill ? ({ cx: prismPill.x + (prismPill.item ? 0 : dynPill.x) + win.centerPill.width / 2 - singleBox.x, w: win.centerPill.width, h: win.centerPill.height, gap: 10, depthFrac: 0.92, slant: singleBox.effChamfer > 0 ? 0.9 : singleBox.effRadius > 0 ? 0.35 : 0, radius: singleBox.effChamfer > 0 ? 0 : Math.min(singleBox.effRadius, 8) }) : null
        radius: (win.shape === "full" && dockedEdge) ? 0 : win.roundEnds ? Math.round(win.barH / 2) : inh("cornerRadius", 8)
        fillMode: win.bezelMerged ? "none" : inh("fill", "solid"); textFloor: 0
        borderMode: win.bezelMerged ? "none" : (win.isBottom && win.barMode === "dock") ? inh("border", "double-bevel") : inh("border", "hairline")
        Accessible.role: Accessible.Pane
        Accessible.name: win.barId + " bar"

        HoverHandler {
            enabled: win.revealMode !== "all" && win.revealTrigger === "pinned"
            onHoveredChanged: win.setRevealZoneHover("single", hovered)
        }
        TapHandler {
            enabled: win.revealMode !== "all" && win.revealClickPin
            acceptedButtons: Qt.MiddleButton
            onTapped: win.revealPinned = !win.revealPinned
        }
        NotchMotionHost { id: notchMotionHost; parent: singleBox; z: 1.5; bar: win; hostBox: singleBox }

        Item { id: singleBody; y: 0; width: singleBox.width; height: win.barH }
        // one shared plate behind the centre modules (bars.<id>.groupCenter, default on) instead of one per module
        readonly property bool groupCenter: win.cfg.groupCenter !== false && !inh("buttonStyle", "") && win.shape !== "frameless"
        GroupPlate { id: groupPlate; parent: singleBody; z: -1; barWin: win; chassis: singleBox; target: secC; visible: singleBox.groupCenter && !barPopouts.detached && secC.visible && secC.shown > 0 && !win.isCutout }
        PrismPlate { parent: singleBody; barWin: win; target: secL; section: "left"; padX: Math.min(8, Math.max(0, win.pad - 2)) }
        PrismPlate { parent: singleBody; barWin: win; target: secR; section: "right"; padX: Math.min(8, Math.max(0, win.pad - 2)) }
        BarSection {
            barWin: win; parent: singleBody
            id: secL; name: "left"; inSingleBar: true; budget: win.sideFit.left; x: win.pad; height: win.barH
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
            id: secC; name: "center"; inSingleBar: true; grouped: singleBox.groupCenter; x: win.notchDepth > 0 ? Math.round((singleBox.width - width) / 2) : BarGeometry.centerX(singleBox.width, width, secL.visible ? secL.x + secL.width : 0, secR.visible ? secR.x : singleBox.width, win.pad); height: win.barH
            y: visible ? BarGeometry.centerSeat(win.motionNotchList, win.bezelMerged ? ShellState.barNotches(win.barId) : win.motionNotchList,
                                                win.nmModules, singleBox.width, width, win.isBottom) : 0
            readonly property bool pinned: win.isSectionPinned("center")
            visible: (pinned || win.revealFrac > 0.01) && !win.isCutout
            opacity: (pinned ? 1.0 : win.revealFrac) * inkMount.dim
        }
        BarSection {
            barWin: win; parent: singleBody
            id: secR; name: "right"; inSingleBar: true; budget: win.sideFit.right; x: Math.round(singleBox.width - width - win.pad); height: win.barH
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
            id: notchTabRepeater
            model: win.notchList.length
            Item {
                id: tabWrap
                required property int index
                readonly property var bayData: (index >= 0 && index < win.motionNotchList.length) ? win.motionNotchList[index] : ({})
                readonly property var keys: {
                    const out = []
                    const mods = (index >= 0 && index < win.baseNotches.length && win.baseNotches[index]) ? win.baseNotches[index].modules : null
                    for (const k of mods ? Array.from(mods) : []) if (out.indexOf(k) < 0) out.push(k)
                    if (index === 0) for (const k of win.nmModules) if (out.indexOf(k) < 0) out.push(k)
                    return out
                }
                readonly property real liveD: Number(tabWrap.bayData && tabWrap.bayData.depth) || 0
                readonly property real bottomTickShift: win.isBottom && index === 0 && index < win.notchList.length
                    ? Math.max(0, (Number(win.notchList[0].depth) || 0) - tabWrap.liveD) : 0
                // nothing of the bar's own above or below the bay: its modules stand in the middle of the whole piece
                readonly property real baseH: win.bezelMerged ? Math.max(win.barH, win.frameRim) : win.barH     // a bar thinner than the frame it sits in
                readonly property var seat: NotchFit.bay(bayData, singleBox.width)
                readonly property real roof: win.shape !== "notch" || secC.shown > 0 || (secL.shown > 0 && secL.x + secL.contentW > seat.x0) || (secR.shown > 0 && secR.x + secR.width - secR.contentW < seat.x1) ? 0 : tabWrap.baseH
                readonly property real bandH: Math.max(0, tabWrap.liveD + roof - (tabWrap.liveD >= 24 ? 3 : 2))
                // one clamp for top and bottom: content stays inside the sloped shoulder and below the bay depth
                readonly property var fitData: NotchFit.content(tabWrap.bayData || ({}), singleBox.width, tabWrap.baseH,
                                                                 tabRow.implicitWidth, tabWrap.roof > 0 ? Math.max(22, tabWrap.bandH - 10) : Math.max(22, Math.min(24, tabWrap.bandH)), win.isBottom, tabWrap.roof)
                // Whole modules only. Measurements and the fitted list are imperative.
                property var widths: ({})
                property var pendingWidths: ({})
                property bool widthFlushQueued: false
                property bool refitQueued: false
                property var shownKeys: []
                property int hiddenCount: 0
                readonly property var hiddenKeys: keys.slice(shownKeys.length).filter(k => !(widths[k] <= 0.5))     // one that shows nothing now is not "one more"
                readonly property int gap: fitData.compact ? 6 : 10
                readonly property real innerW: fitData.innerWidth
                function noteWidth(k, w) {
                    if (!k || w < 0 || widths[k] === w || pendingWidths[k] === w) return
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
                readonly property real bayScreenX: singleBox.x + fitData.x
                readonly property bool popoutCovers: !barPopouts.notchJoin && barPopouts.overlapsBay(bayScreenX, fitData.width)
                readonly property bool bentoCovers: win.bentoView !== "" && win.bentoPanel !== null && win.bentoPanel.openT > 0.01 && !win.bentoPanel.notchJoin
                    && win.bentoPanel.mouthX2 > bayScreenX + 2 && win.bentoPanel.mouthX1 < bayScreenX + fitData.width - 2
                readonly property real coverReveal: popoutCovers ? barPopouts.reveal : (bentoCovers && win.bentoPanel ? win.bentoPanel.openT : 0)
                readonly property bool coveredByOverlay: popoutCovers || bentoCovers
                visible: keys.length > 0 && fitData.visible
                enabled: !coveredByOverlay
                clip: true
                x: fitData.x
                y: win.isBottom ? (1 + tabWrap.bottomTickShift + win.barH - tabWrap.baseH) : (tabWrap.baseH - tabWrap.roof + (tabWrap.liveD >= 24 ? 2 : 1))
                width: fitData.width
                height: tabWrap.bandH
                opacity: Math.min(1, Math.max(0, (liveD - Math.min(22, Number(win.baseNotches[index]?.depth) || 22) + 10) / 10)) * Math.max(0, 1 - coverReveal * 2.5)
                Keys.onShortcutOverride: event => {
                    if (event.key === Qt.Key_Escape && notchMotionHost.handlesEscape(tabWrap.index)) event.accepted = true
                }
                Keys.onEscapePressed: event => event.accepted = notchMotionHost.closeFromKeyboard(tabWrap.index)
                Rectangle {
                    visible: tabWrap.roof === 0 && win.barH >= 24 && !win.bezelMerged && !ShellState.barLineless && tabWrap.liveD >= 28 && tabWrap.fitData.innerWidth > 16 && !tabWrap.coveredByOverlay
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
                        // all stay built, and one that does not fit is hidden: rebuilt at each refit they measured small, and it never came to rest
                        model: tabWrap.keys
                        ModuleSlot {
                            required property string modelData; required property int index
                            overflowHidden: index >= tabWrap.shownKeys.length; key: modelData; section: "notch" + tabWrap.index
                            notchMaxH: tabWrap.fitData.height
                            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                            onImplicitWidthChanged: if (implicitWidth > 0) tabWrap.noteWidth(modelData, implicitWidth); function fold() { if (folded && !overflowHidden) tabWrap.noteWidth(modelData, 0) } onFoldedChanged: Qt.callLater(fold); onOverflowHiddenChanged: Qt.callLater(fold)   // no battery: no room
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

    FrameStep {     // a stepped bar in the frame: the frame's edge carries the step
        bar: win; box: singleBox; rim: win.frameRim; quiet: singleBox.stepQuiet; z: -1
        groups: win.single ? singleBox.stepGroups : [leftBox, centerBox, rightBox].map(s => ({ c: s.x + s.width / 2 - singleBox.x, w: s.visible ? s.width : 0 }))
    }
    // publishes the live (animated) bays to this screen's bezel plate; see plateBays above
    FrameNotchReporter {
        barKey: win.outputName + ":" + win.barId
        bays: win.plateBays; active: win.plateBays.length > 0
    }
}
