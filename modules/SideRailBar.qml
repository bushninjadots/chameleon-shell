pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import "./bar/BarGeometry.js" as BarGeometry
import "./bar/ModuleCatalog.js" as Catalog
import "./bar/BarKeys.js" as BarKeys
import "../components/StepShape.js" as StepShape
import qs.modules.bar

// SideRailBar — vertical left/right screen-edge bar with islands, pill, notch (left/right bays), and full topologies.
PanelWindow {
    id: win

    property string barId: "left"
    property string edge: barId === "right" ? "right" : "left"
    readonly property bool isRight: edge === "right"
    readonly property bool isBottom: false
    readonly property bool vertical: true
    readonly property bool isCorner: false
    readonly property var cfg: ShellState.bar(barId)
    readonly property string outputName: screen ? screen.name : ""

    function inh(k, fb) { const v = ShellState.barValue(barId, k); return v === undefined ? fb : v }
    readonly property string frameMode: ShellState.frameModeOf(barId)
    readonly property bool bezelMerged: frameMode === "fused"
    readonly property real floatOffX: frameMode === "floating" ? ShellState.bezelWidth : 0
    readonly property string shape: cfg.shape || ShellState.barValue(barId, "shape") || "islands"
    readonly property bool roundEnds: BarGeometry.roundEnds(shape, ShellState.geometry, barId)
    readonly property string attach: bezelMerged ? "flush" : (cfg.attach || (shape === "full" ? "flush" : "floating"))
    readonly property bool single: ["pill", "notch", "full"].indexOf(shape) >= 0
    readonly property real inset: ((shape === "full" && attach === "flush") || bezelMerged) ? 0 : Math.max(0, BarGeometry.numberOr(cfg.gapsOut, 6))
    readonly property real islandGap: BarGeometry.numberOr(cfg.islandGap, 8)
    readonly property real barW: Math.max(BarGeometry.railMin(cfg), Math.min(72, BarGeometry.numberOr(cfg.width, 38)))
    readonly property real barH: barW
    readonly property real rawInset: inset
    readonly property bool compactPressure: true
    readonly property string density: ShellState.barValue(barId, "density") || "compact"

    readonly property var baseNotches: {
        const list = Array.isArray(cfg.notches) ? cfg.notches : []
        const drag = Ui.notchDrag
        if (drag && drag.barId === barId && drag.targetEdge === barId) {
            return list.map((n, i) => i === drag.index ? Object.assign({}, n, {
                edge: isRight ? "left" : "right", pos: drag.pos, width: drag.width, depth: drag.depth, slope: drag.slope, radius: drag.radius, curve: drag.curve
            }) : n)
        }
        if (drag && drag.targetEdge === barId && drag.barId !== barId) {
            return list.concat([{ edge: isRight ? "left" : "right", pos: drag.pos, width: drag.width, depth: drag.depth, slope: drag.slope, radius: drag.radius, curve: drag.curve }])
        }
        return list.map(n => Object.assign({}, n, { edge: isRight ? "left" : "right" }))
    }
    readonly property var notchList: (shape === "notch" || (Ui.notchDrag && Ui.notchDrag.targetEdge === barId)) ? baseNotches : []
    readonly property real notchDepth: notchList.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0)
    readonly property real dragNotchExtra: (Ui.notchDrag && Ui.notchDrag.targetEdge === barId) ? 56 : (Ui.editMode ? 48 : 0)

    readonly property var _cTop: Ui.cornerSizes[outputName + ":" + (isRight ? "tr" : "tl")] || null
    readonly property var _cBot: Ui.cornerSizes[outputName + ":" + (isRight ? "br" : "bl")] || null
    // ── a panel that hangs from the bar (bar/SideBloom.qml): where the bar's free edge is, and the bay as wide as the panel needs it
    property var sidePanel: null
    function edgeAt(section) {
        const n = String(section).indexOf("notch") === 0 ? notchList[Number(String(section).slice(5)) || 0] : null, rim = isRight ? ShellState.bezelRight : ShellState.bezelLeft
        if (n) return (bezelMerged ? rim : inset + barW) + (Number(n.depth) || 0)
        return bezelMerged ? Math.max(rim, barW) : (attach === "flush" ? 0 : inset) + barW
    }
    readonly property var liveNotches: {
        const p = sidePanel, g = p ? 1 - (1 - p.reveal) * (1 - p.reveal) : 0
        if (!(g > 0) || p.notch < 0) return notchList
        return notchList.map((n, i) => {
            if (i !== p.notch) return n
            const c = notchY(n), half = (Number(n.width) || 0) / 2, need = Number(n.slope !== undefined ? n.slope : n.depth) + p.flare + 4
            const y0 = Math.min(c - half, p.way.x - railSingle.y - need), y1 = Math.max(c + half, p.way.x + p.way.w - railSingle.y + need)
            const a = c - half + (y0 - c + half) * g, b = c + half + (y1 - c - half) * g
            return Object.assign({}, n, { pos: Math.max(2, (a + b) / 2), width: b - a })
        })
    }
    function notchY(n) { return Number(n.pos) > 1 ? Number(n.pos) : (Number(n.pos) || 0.5) * railSingle.height }   // along the bar's own box; the frame's bay follows it
    // in a frame the corner piece starts at the frame's rim, not at the screen's edge (CornerDock.marginY)
    function cornerMargin(id) { return ShellState.bezelWidth <= 0 ? 0 : (id === "top" ? ShellState.bezelRimTop : ShellState.bezelRimBottom) + (ShellState.frameModeOf(id) === "fused" ? 0 : 6) }
    readonly property real topClear: Math.max(ShellState.topBarReservedHeight, ShellState.bezelWidth > 0 ? ShellState.bezelRimTop : 0, (_cTop && _cTop.h > 0) ? (_cTop.h + islandGap + cornerMargin("top")) : 0)
    readonly property real botClear: Math.max(ShellState.bottomBarReservedHeight, ShellState.bezelWidth > 0 ? ShellState.bezelRimBottom : 0, (_cBot && _cBot.h > 0) ? (_cBot.h + islandGap + cornerMargin("bottom")) : 0)

    readonly property int modCount: (cfg.top || []).length + (cfg.center || []).length + (cfg.bottom || []).length
    readonly property bool activeRail: cfg.enabled !== false && (modCount > 0 || notchList.length > 0)
    readonly property real screenOriginX: screen ? (isRight ? screen.width - width - floatOffX : floatOffX) : 0
    readonly property real screenOriginY: topClear

    property string bentoView: ""
    property real bentoAnchorX: isRight && screen ? screen.width - barW - inset : barW + inset
    property string dragKey: ""
    property real dragX: 0
    property real dragY: 0
    signal settingsRequested()
    onSettingsRequested: Ui.settingsOpen = !Ui.settingsOpen
    function toggleBento(v) {   // same contract as DynamicBar: animated close, a press mid-close reopens
        const want = v || "home"
        if (bentoPanel && bentoPanel.closing) { bentoPanel.cancelClose(); if (v) bentoView = want; return }
        const nxt = bentoView === want ? "" : want
        if (nxt === "" && bentoPanel && !Theme.reducedMotion) bentoPanel.requestClose()
        else bentoView = nxt
    }
    readonly property var bentoPanel: bentoLoader.item
    property bool bentoKeyboardOpened: false
    Timer { id: bentoSwap; interval: 80; onTriggered: if (win.bentoView && !bentoLoader.item) bentoLoader.setSource("BentoControlCenter.qml", { bar: win, keyboardOpened: win.bentoKeyboardOpened }) }
    function openBento(v) { if (bentoPanel && bentoPanel.closing) bentoPanel.cancelClose(); bentoView = v || "home" }

    function resolveModuleSource(k) { return Catalog.resolveModuleSource(k) }

    Loader { id: bentoLoader; onStatusChanged: if (status === Loader.Error) win.bentoView = "" }
    onBentoViewChanged: {
        const hadKeys = win.keyMode
        if (bentoView && !bentoLoader.item) win.bentoKeyboardOpened = hadKeys
        if (bentoView) { Ui.islandPopup = ""; Ui.barKeys = "" }
        // a turn later when the rail held the keys: dropping its grab in this tick can clear Bento's new one (as DynamicBar)
        if (bentoView && !bentoLoader.item) bentoSwap.restart()
        else if (!bentoView) { bentoSwap.stop(); bentoLoader.source = "" }
    }

    visible: ShellState.barGeometryReady && activeRail
    anchors { left: !isRight; right: isRight; top: true; bottom: true }
    margins.top: topClear
    margins.bottom: botClear
    margins.left: !isRight ? floatOffX : 0
    margins.right: isRight ? floatOffX : 0
    implicitWidth: Math.ceil(barW + notchDepth + (attach === "flush" ? 0 : inset) + dragNotchExtra + stepRoom) + 4 + Shadows.room
    readonly property real stepRoom: inh("border", "") === "stepped" ? StepShape.room(inh("stepShape", ""), inh("stepShow", ""), true) : 0     // a step that comes out
    exclusionMode: cfg.exclusiveZone !== false && !bezelMerged && !away.hides ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: activeRail && cfg.exclusiveZone !== false && !bezelMerged && !away.hides ? Math.round(barW + notchDepth + (attach === "flush" ? 0 : inset) + floatOffX) : -1     // -1, never 0: a zone puts the mode back to Normal
    color: "transparent"
    WlrLayershell.namespace: "chameleon-" + barId + "-rail"
    WlrLayershell.layer: WlrLayer.Top
    // chameleon-89x: keyboard mode, reached with F6 / Shift+F6 from any bar on this output (same contract as DynamicBar:
    // Tab / Shift+Tab, Enter / Space, Escape leaves, a click elsewhere leaves, popups hand the keys back to the opener)
    readonly property string keyTarget: BarKeys.target(outputName, barId)
    readonly property bool keyMode: visible && BarKeys.railActive(cfg) && Ui.barKeys !== "" && Ui.barKeys === keyTarget
    property bool keyboardGrabArmed: false
    WlrLayershell.keyboardFocus: keyMode ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    onKeyModeChanged: {
        keyboardGrabArmed = false
        if (keyMode) { keyboardArm.restart(); Qt.callLater(win.focusFirstModule) } else keyboardArm.stop()
    }
    Timer { id: keyboardArm; interval: 100; onTriggered: win.keyboardGrabArmed = win.keyMode }
    HyprlandFocusGrab {
        windows: [win]
        active: win.keyMode && win.keyboardGrabArmed
        onCleared: if (win.keyMode) Ui.barKeys = ""
    }
    function focusFirstModule() {
        const back = Ui.keyReturnItem
        Ui.keyReturnItem = null
        if (back && back.visible && back.Window.window === win.contentItem.Window.window) { back.forceActiveFocus(Qt.TabFocusReason); return }
        const it = win.contentItem.nextItemInFocusChain(true); if (it) it.forceActiveFocus(Qt.TabFocusReason)
    }
    function keyRing() {
        return BarKeys.ring(outputName, { bottom: BarGeometry.metrics(ShellState.bar("bottom"), true, {}, false).active,
                                          left: BarKeys.railActive(ShellState.bar("left")), right: BarKeys.railActive(ShellState.bar("right")) })
    }
    Shortcut { enabled: win.keyMode; sequence: "Escape"; onActivated: Ui.barKeys = "" }
    Shortcut { enabled: win.keyMode; sequence: "F6"; onActivated: Ui.barKeys = BarKeys.step(win.keyTarget, win.keyRing(), 1) }
    Shortcut { enabled: win.keyMode; sequence: "Shift+F6"; onActivated: Ui.barKeys = BarKeys.step(win.keyTarget, win.keyRing(), -1) }
    mask: Ui.editMode ? null : away.still ? railMask : away.mask
    BarAway {
        id: away
        bar: win; span: win.width; rim: win.floatOffX + (win.attach === "flush" ? 0 : win.inset); corner0: win.topClear; corner1: win.botClear
        held: win.keyMode || Ui.editMode || win.bentoView !== "" || win.sidePanel !== null || Ui.drag !== null || win.dragNotchExtra > 0 || Ui.previewBarReveal && Ui.previewRevealBarId === win.barId
    }

    Region {
        id: railMask
        Region { item: win.single ? railSingle : null }
        Region { item: !win.single && !colTop.blank ? colTop : null }
        Region { item: !win.single && !colMid.blank ? colMid : null }
        Region { item: !win.single && !colBot.blank ? colBot : null }
    }

    function collectSlotMids(colItem, out) {
        if (!colItem || !colItem.children) return
        for (let i = 0; i < colItem.children.length; i++) {
            const ch = colItem.children[i]
            if (ch.isModuleSlot === true && ch.key && ch.height > 0.5) {
                const p = ch.mapToItem(null, 0, ch.height / 2)
                out.push({ key: ch.key, mid: screenOriginY + p.y })
            } else if (ch.isModuleSlot !== true) collectSlotMids(ch, out)
        }
    }
    function railSlots(secName) {
        const out = []
        if (win.single) {
            const col = secName === "top" ? sColTop : secName === "center" ? sColMid : sColBot
            collectSlotMids(col, out)
        } else {
            const isl = secName === "top" ? colTop : secName === "center" ? colMid : colBot
            collectSlotMids(isl, out)
        }
        return out
    }
    function syncRectReport() {
        const key = outputName + ":" + barId
        if (!Ui.editMode || !visible) { Ui.reportBarRect(key, null); return }
        const off = attach === "flush" ? 0 : inset
        const bx = isRight ? (screenOriginX + width - barW - off) : (screenOriginX + off)
        Ui.reportBarRect(key, {
            barId: barId, edge: edge, x: bx, y: screenOriginY, w: barW, h: height,
            bodyX: bx, bodyY: screenOriginY, bodyW: barW, bodyH: height,
            notches: baseNotches,
            slots: { top: railSlots("top"), center: railSlots("center"), bottom: railSlots("bottom") }
        })
    }
    onVisibleChanged: Qt.callLater(syncRectReport)
    onWidthChanged: Qt.callLater(syncRectReport)
    onHeightChanged: Qt.callLater(syncRectReport)
    onBarWChanged: Qt.callLater(syncRectReport)
    onNotchListChanged: Qt.callLater(syncRectReport)
    Connections {
        target: Ui
        function onEditModeChanged() { Qt.callLater(win.syncRectReport) }
    }
    Connections {
        target: ShellState
        function onLayoutChanged() { if (Ui.editMode) Qt.callLater(win.syncRectReport) }
    }

    readonly property var flatEdgeCorners: isRight
        ? ({ tr: { radius: 0, chamfer: 0 }, br: { radius: 0, chamfer: 0 } })
        : ({ tl: { radius: 0, chamfer: 0 }, bl: { radius: 0, chamfer: 0 } })
    readonly property real padY: Math.max(8, (Number(inh("chamferSize", 0)) || 0) + 4, win.roundEnds ? 14 : 0, Math.min(Number(inh("cornerRadius", 8)) || 8, 12))

    PanelShadows { part: "bar" }
    AdaptiveContainer {
        id: railSingle; casts: true; onBar: true
        visible: win.single
        edge: win.edge
        barId: win.barId
        chassisProfile: win.shape === "pill" ? "inherit" : "island"; stepKey: win.outputName + ":" + win.barId
        stepGroups: [sColTop, sColMid, sColBot].map(c => ({ c: c.y + c.height / 2, w: c.height }))
        x: win.isRight ? (win.width - width - (win.attach === "flush" ? 0 : win.inset)) : (win.attach === "flush" ? 0 : win.inset)
        y: win.attach === "flush" ? 0 : 4
        width: win.barW + win.notchDepth
        height: Math.max(48, win.height - y * 2)
        notches: win.liveNotches
        corners: win.attach === "flush" ? win.flatEdgeCorners : inh("corners", null)
        radius: (win.shape === "full" && win.attach === "flush") ? 0 : win.roundEnds ? Math.round(win.barW / 2) : inh("cornerRadius", 8)
        fillMode: win.bezelMerged ? "none" : inh("fill", "solid"); textFloor: win.bezelMerged ? 0 : 0.5
        refractScreen: win.screen
        prismWindowOrigin: Qt.point((win.screen?.x || 0) + win.screenOriginX, (win.screen?.y || 0) + win.topClear)
        borderMode: win.bezelMerged ? "none" : inh("border", "hairline")

        Column {
            id: sColTop
            y: win.padY
            width: win.barW
            spacing: win.islandGap
            anchors.horizontalCenter: parent.horizontalCenter
            Repeater {
                model: win.cfg.top || []
                BarModuleSlot { required property string modelData; barWin: win; key: modelData; section: "top"; inSingleBar: true; anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined }
            }
        }
        Column {
            id: sColMid
            width: win.barW
            spacing: win.islandGap
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(sColTop.height > 0 ? sColTop.y + sColTop.height + win.islandGap : win.padY, Math.min(Math.round((parent.height - height) / 2), sColBot.y - win.islandGap - height))
            Repeater {
                model: win.cfg.center || []
                BarModuleSlot { required property string modelData; barWin: win; key: modelData; section: "center"; inSingleBar: true; anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined }
            }
        }
        Column {
            id: sColBot
            width: win.barW
            spacing: win.islandGap
            anchors.bottom: parent.bottom; anchors.bottomMargin: win.padY
            anchors.horizontalCenter: parent.horizontalCenter
            Repeater {
                model: win.cfg.bottom || []
                BarModuleSlot { required property string modelData; barWin: win; key: modelData; section: "bottom"; inSingleBar: true; anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined }
            }
        }
        Repeater {
            model: win.notchList
            Item {
                id: railTabWrap
                required property var modelData
                required property int index
                readonly property var keys: Array.isArray(modelData.modules) ? modelData.modules : (modelData.modules ? Array.from(modelData.modules) : [])
                readonly property real posY: win.notchY(modelData)
                readonly property real liveD: Number(modelData.depth) || 0
                visible: keys.length > 0 && liveD >= 22
                clip: true
                // the bay hangs outside the bar's body on both sides, so on the right it starts left of zero
                x: (win.isRight ? 1 : -1) * (win.bezelMerged ? 4 : 0) + (win.isRight ? -Math.round((liveD + width) / 2) : (win.barW + Math.round((Math.max(24, liveD) - width) / 2)))
                y: Math.round(posY - height / 2)
                width: Math.min(Math.max(24, liveD - 4), colBay.implicitWidth + 4)
                height: Math.min(Math.max(24, (Number(modelData.width) || 120) - 24), colBay.implicitHeight + 4)
                Column {
                    id: colBay
                    anchors.centerIn: parent
                    spacing: 4
                    Repeater {
                        model: railTabWrap.visible ? railTabWrap.keys : []
                        BarModuleSlot { required property string modelData; barWin: win; key: modelData; section: "notch" + railTabWrap.index; forceVertical: true; notchMaxH: Math.max(20, railTabWrap.liveD - 6); anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined }
                    }
                }
            }
        }
    }

    FrameNotchReporter {
        barKey: win.outputName + ":" + win.barId
        bays: win.bezelMerged ? win.liveNotches.map(n => ({ pos: Math.max(2, win.topClear + railSingle.y + win.notchY(n) - ShellState.bezelRimTop), width: Number(n.width), depth: Number(n.depth), slope: Number(n.slope !== undefined ? n.slope : n.depth), radius: Number(n.radius) || 0, curve: n.curve || "" })) : []
        active: win.bezelMerged && win.notchList.length > 0
    }

    RailSection { barWin: win; id: colTop; secName: "top"; y: 4 }
    // centred while there is room; long top or bottom sections push it along instead of covering it
    RailSection { barWin: win; id: colMid; secName: "center"; y: Math.max(colTop.blank ? 4 : colTop.y + colTop.height + win.islandGap,
        Math.min(Math.round((win.height - height) / 2), (colBot.blank ? win.height : colBot.y) - win.islandGap - height)) }
    RailSection { barWin: win; id: colBot; secName: "bottom"; y: Math.max(0, win.height - height - 4) }
    FrameStep { bar: win; box: railSingle; rim: win.isRight ? ShellState.bezelRight : ShellState.bezelLeft; groups: railSingle.stepGroups; quiet: win.bentoView !== ""; z: -1 }
    PointerInkLayer { anchors.fill: parent; z: 55; barMode: true; vertical: true; active: win.visible && !Ui.editMode }   // pointer ink wake (layout.pointerInk)
}
