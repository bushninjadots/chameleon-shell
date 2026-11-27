pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs.services
import qs.components
import qs.modules.bar   // registers the folder so modules loaded by URL find BarLabel / Module

// DynamicBar — dual-edge parametric bar ("top" or "bottom") in any topology:
//   top:    islands | frameless | pill | notch | full  (+ floating / flush / center-flush + per-module split)
//   bottom: off (unmapped) | ruler (22px whisper calibration strip) | islands | dock | notched (upward mirrored notches)
PanelWindow {
    id: win

    property string barId: "top"
    property string edge: barId === "bottom" ? "bottom" : "top"
    readonly property bool isBottom: edge === "bottom"
    readonly property var cfg: ShellState.bar(barId)
    readonly property string barMode: cfg.mode || (isBottom ? "off" : "normal")
    readonly property bool isRuler: isBottom && barMode === "ruler"
    readonly property bool activeBar: cfg.enabled !== false && (!isBottom || barMode !== "off")

    readonly property string outputName: screen ? screen.name : ""
    readonly property var sp: ShellState.screenProfile(outputName)
    readonly property string shape: {
        if (isBottom) {
            if (barMode === "dock") return "full"
            if (barMode === "notched") return "notch"
            if (barMode === "islands") return "islands"
            return cfg.shape || "islands"
        }
        return sp.barShape || cfg.shape || "islands"
    }
    readonly property string attach: cfg.attach || (shape === "full" ? "flush" : "floating")
    readonly property bool centerFlush: attach === "center-flush"
    readonly property bool single: !isRuler && !centerFlush && (shape === "pill" || shape === "notch" || shape === "full")
    readonly property real rawInset: cfg.gapsOut !== undefined ? Number(cfg.gapsOut) : 6
    readonly property real inset: (shape === "full" && attach === "flush") ? 0 : rawInset
    readonly property real islandGap: cfg.islandGap !== undefined ? Number(cfg.islandGap) : 8
    readonly property real edgeGap: (isRuler || attach === "flush") ? 0 : inset
    readonly property real barH: isRuler ? Math.min(28, Number(cfg.height) > 0 ? Number(cfg.height) : 22)
                               : (isBottom && barMode === "dock" ? (Number(cfg.height) >= 26 ? Number(cfg.height) : 36) : (Number(cfg.height) || 30))
    readonly property var baseNotches: {
        if (!single || shape !== "notch") return []
        const list = cfg.notches || []
        if (list.length > 0) return list
        return [{ edge: isBottom ? "top" : "bottom", pos: 0.5, width: 260, depth: 24, slope: 24, radius: 0 }]
    }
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
    readonly property bool revealActive: revealMode === "all" || revealHoverOpen || revealPinned || revealEventPeek
                                      || anyExpanderOpen || Ui.previewBarReveal || (!isBottom && Ui.editMode)
                                      || drawerOpen || connOpen || mixerOpen
    property real revealFrac: revealActive ? 1.0 : 0.0
    Behavior on revealFrac { NumberAnimation { duration: 230; easing.type: Easing.OutCubic } }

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
    readonly property real nmExtDepth: nmCfg.extendDepth !== undefined ? Math.max(8, Number(nmCfg.extendDepth)) : 22
    readonly property real nmExtWidth: nmCfg.extendWidth !== undefined ? Math.max(0, Number(nmCfg.extendWidth)) : 140
    readonly property var nmModules: Array.isArray(nmCfg.modules) ? nmCfg.modules.filter(k => k && !ShellState.isExpanderKey(k)) : []
    readonly property var nmEvents: Array.isArray(nmCfg.peekOnEvents) ? nmCfg.peekOnEvents : []
    readonly property int nmHoldMs: nmCfg.peekHoldMs !== undefined ? Math.max(500, Number(nmCfg.peekHoldMs)) : 3000

    property bool notchHovered: false
    property bool notchHoverOpen: false
    property bool notchPinned: false
    property bool notchEventPeek: false
    readonly property bool notchTriggered: notchHoverOpen || notchPinned || notchEventPeek || anyExpanderOpen
                                        || Ui.previewNotch || (!isBottom && Ui.editMode)
    property real notchProgress: notchTriggered ? 1.0 : 0.0
    Behavior on notchProgress { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

    onNotchHoveredChanged: {
        if (nmBehavior === "static" || Ui.editMode) return
        if (nmTrigger === "hover" || nmTrigger === "hover+click") {
            if (notchHovered) {
                notchCloseTimer.stop()
                if (!notchHoverOpen) {
                    if (nmOpenMs <= 0) notchHoverOpen = true
                    else notchOpenTimer.restart()
                }
            } else {
                notchOpenTimer.stop()
                if (notchHoverOpen) notchCloseTimer.restart()
            }
        }
    }
    Timer { id: notchOpenTimer; interval: Math.max(1, win.nmOpenMs); onTriggered: if (win.notchHovered) win.notchHoverOpen = true }
    Timer { id: notchCloseTimer; interval: win.nmCloseMs; onTriggered: if (!win.notchHovered) win.notchHoverOpen = false }
    Timer { id: notchPeekTimer; interval: win.nmHoldMs; onTriggered: win.notchEventPeek = false }

    function triggerBarEvent(kind) {
        if (!_motionReady) return
        if (revealMode !== "all" && revealEvents.indexOf(kind) >= 0) {
            revealEventPeek = true
            revealPeekTimer.restart()
        }
        if (nmBehavior !== "static" && nmEvents.indexOf(kind) >= 0) {
            notchEventPeek = true
            notchPeekTimer.restart()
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

    readonly property var notchList: {
        if (baseNotches.length === 0) return []
        const p = notchProgress
        const beh = nmBehavior
        return baseNotches.map(n => {
            const baseD = Number(n.depth) || 24
            const baseW = Number(n.width) || 260
            const baseS = n.slope !== undefined ? Number(n.slope) : baseD
            let d = baseD, w = baseW, s = baseS
            if (beh === "fold-in") {
                d = baseD * p
                s = baseS * p
                w = baseW * (0.72 + 0.28 * p)
            } else if (beh === "fold-away") {
                const inv = 1.0 - p
                d = baseD * inv
                s = baseS * inv
            } else if (beh === "extend") {
                d = baseD + nmExtDepth * p
                s = baseS + Math.min(nmExtDepth * 0.55, 14) * p
                w = baseW + nmExtWidth * p
            }
            return Object.assign({}, n, { depth: d < 0.4 ? 0 : d, width: w, slope: s })
        })
    }
    readonly property real notchDepth: notchList.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0)
    readonly property real maxNotchHeadroom: {
        if (baseNotches.length > 0) {
            const baseMax = baseNotches.reduce((m, n) => Math.max(m, Number(n.depth) || 24), 0)
            return nmBehavior === "extend" ? (baseMax + nmExtDepth) : baseMax
        }
        if ((centerFlush || hasExtendedChild) && nmBehavior !== "static")
            return nmExtDepth
        return 0
    }
    readonly property var flatEdgeCorners: isBottom
        ? ({ bl: { radius: 0, chamfer: 0 }, br: { radius: 0, chamfer: 0 } })
        : ({ tl: { radius: 0, chamfer: 0 }, tr: { radius: 0, chamfer: 0 } })
    readonly property string density: ShellState.barValue(barId, "density") || "compact"

    function modOv(section, key) {
        return (ShellState.layout.moduleOverrides || {})[win.barId + "." + section + "." + key] || {}
    }
    function isModSplit(section, key) {
        const ov = modOv(section, key)
        return ov.split === true || Boolean(ov.attach && ov.attach !== "inherit")
    }
    readonly property bool hasExtendedChild: !isRuler && (centerFlush || ["left", "center", "right"].some(s => (cfg[s] || []).some(k => {
        const ov = modOv(s, k)
        return ov.attach === "floating" || ov.attach === "notch"
    })))
    readonly property real effectiveExtraH: (edgeGap === 0 && hasExtendedChild) ? rawInset : 0

    property bool drawerOpen: false
    Loader {
        id: drawer
        onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: drawer failed to load"); win.drawerOpen = false }
    }
    onDrawerOpenChanged: { if (drawerOpen) { connOpen = false; mixerOpen = false } drawerOpen ? drawer.setSource("TacticalIsland.qml", { bar: win }) : drawer.source = "" }

    property bool connOpen: false
    property bool mixerOpen: false
    Loader { id: connLoader; onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: connections drawer failed"); win.connOpen = false } }
    Loader { id: mixerLoader; onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: mixer drawer failed"); win.mixerOpen = false } }
    onConnOpenChanged: { if (connOpen) { drawerOpen = false; mixerOpen = false } connOpen ? connLoader.setSource("ConnectionsDrawer.qml", { bar: win }) : connLoader.source = "" }
    onMixerOpenChanged: { if (mixerOpen) { drawerOpen = false; connOpen = false } mixerOpen ? mixerLoader.setSource("MixerDrawer.qml", { bar: win }) : mixerLoader.source = "" }

    signal settingsRequested()
    onSettingsRequested: Ui.settingsOpen = !Ui.settingsOpen

    visible: activeBar
    anchors {
        top: !isBottom
        bottom: isBottom
        left: true
        right: true
    }
    implicitHeight: isRuler ? barH : (edgeGap + barH + effectiveExtraH + maxNotchHeadroom + 4 + (!isBottom && Ui.editMode ? 30 : 0))
    exclusiveZone: (!activeBar || cfg.exclusiveZone === false) ? 0 : (isRuler ? barH : edgeGap + barH + effectiveExtraH)
    color: "transparent"
    WlrLayershell.namespace: isBottom ? "chameleon-bottom-bar" : "chameleon-bar"
    WlrLayershell.layer: WlrLayer.Top

    // only the drawn / visible boxes take input; collapsed hover-reveal wings and folded notches stay click-through
    property Region normalMask: Region {
        Region { item: win.isRuler ? rulerBar : null }
        Region { item: !win.isRuler && win.revealMode !== "all" && win.revealTrigger === "edge" ? edgeHotspot : null }
        Region { item: !win.isRuler && win.single ? singleBox : null }
        Region { item: !win.isRuler && !win.single && (win.isSectionPinned("left") || win.revealFrac > 0.05) ? leftBox : null }
        Region { item: !win.isRuler && !win.single && (win.isSectionPinned("center") || win.revealFrac > 0.05) ? centerBox : null }
        Region { item: !win.isRuler && !win.single && (win.isSectionPinned("right") || win.revealFrac > 0.05) ? rightBox : null }
    }
    mask: (!isBottom && Ui.editMode) ? null : normalMask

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

    readonly property var registry: ({
        workspaces: "bar/WorkspacesModule.qml", clock: "bar/ClockModule.qml", net: "bar/NetModule.qml",
        volume: "bar/VolumeModule.qml", sysstatus: "bar/SysStatusModule.qml", cpumem: "bar/CpuMemModule.qml",
        settings: "bar/SettingsModule.qml",
        cpumeter: "bar/CpuMeterModule.qml", memmeter: "bar/MemMeterModule.qml",
        audiometer: "bar/AudioMeterModule.qml", barcode: "bar/BarcodeModule.qml",
        visualizer: "bar/VisualizerModule.qml",
        notifications: "bar/NotificationsModule.qml",
        tray: "bar/TrayModule.qml",
        layout: "bar/LayoutModule.qml",
        expander: "bar/ExpanderModule.qml"
    })
    function resolveModuleSource(k) {
        if (!k) return ""
        if (registry[k]) return registry[k]
        if (ShellState.isExpanderKey(k)) return "bar/ExpanderModule.qml"
        return ""
    }

    // ── one module, loaded in isolation; gets its own box when overridden (or split inside a single bar)
    component ModuleSlot: Item {
        id: slot
        readonly property bool isModuleSlot: true
        required property string key
        required property string section
        property bool insideSplitIsland: false
        property bool inSingleBar: false
        readonly property string moduleKey: win.barId + "." + section + "." + key
        readonly property var ov: (ShellState.layout.moduleOverrides || {})[moduleKey] || {}
        readonly property bool isSplit: ov.split === true || Boolean(ov.attach && ov.attach !== "inherit")
        readonly property string modAttach: (ov.attach && ov.attach !== "inherit") ? ov.attach : "floating"
        readonly property bool modDockedEdge: inSingleBar && isSplit && (modAttach === "flush" || modAttach === "notch")
        readonly property bool modNotch: inSingleBar && isSplit && modAttach === "notch"
        readonly property bool hasShapeOv: Boolean(ov.shapeOverride && ov.shapeOverride !== "inherit")
        readonly property bool boxed: !insideSplitIsland && (isSplit || hasShapeOv || ["fill", "border", "borderSize", "borderColor", "chamferSize", "chamferAngle", "cornerRadius", "skewAngle", "opacity"].some(k => ov[k] !== undefined))
        readonly property string dens: ov.density || win.density
        readonly property real pad: boxed ? (ov.shapeOverride === "parallelogram" ? 12 : 8) : 0
        readonly property real handleW: !win.isBottom && Ui.editMode && section.indexOf("notch") !== 0 ? 12 : 0
        readonly property bool isSelected: Ui.selected !== null && Ui.selected.moduleKey === moduleKey && Ui.selected.barId === win.barId
        opacity: win.dragKey === key ? 0.35 : 1
        implicitWidth: (loader.item ? loader.item.implicitWidth : 0) + pad * 2 + handleW
        implicitHeight: modNotch ? (win.barH + win.rawInset) : Math.max(20, (loader.item ? loader.item.implicitHeight : 0) + (boxed ? 6 : 0))

        AdaptiveContainer {
            visible: slot.boxed
            edge: win.edge
            x: 0
            y: slot.modDockedEdge
                ? (win.isBottom ? 0 : -((win.barH - slot.height) / 2 + (win.attach === "flush" ? 0 : win.inset)))
                : 0
            width: slot.width
            height: slot.modNotch ? (win.barH + win.rawInset) : (slot.modDockedEdge ? win.barH : slot.height)
            barId: win.barId
            moduleKey: slot.moduleKey
            corners: slot.modDockedEdge ? win.flatEdgeCorners : null
            chamfer: (slot.modNotch && slot.ov.chamferSize === undefined && slot.ov.cornerRadius === undefined) ? Math.max(10, inh("chamferSize", 0)) : inh("chamferSize", 0)
        }
        Text {
            visible: slot.handleW > 0
            anchors.verticalCenter: parent.verticalCenter
            text: "::"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
        }
        Rectangle {
            visible: slot.isSelected
            anchors.fill: parent; anchors.margins: -4
            color: "transparent"; border.width: 1; border.color: Theme.signal
        }
        Loader {
            id: loader
            x: slot.pad + slot.handleW
            anchors.verticalCenter: parent.verticalCenter
            source: win.resolveModuleSource(slot.key)
            onStatusChanged: if (status === Loader.Error) console.warn("chameleon: module failed:", slot.key)
            onLoaded: {
                item.bar = win
                item.barId = win.barId
                item.moduleKey = Qt.binding(() => slot.moduleKey)
                item.density = Qt.binding(() => slot.dens)
                item.accentName = Qt.binding(() => slot.ov.accent || "")
                item.textRole = Qt.binding(() => slot.ov.textColor || "")
                item.shapeOverride = Qt.binding(() => slot.ov.shapeOverride || "inherit")
            }
        }
        // Specific-module hover-reveal trigger (when bar.reveal.trigger === "module")
        HoverHandler {
            enabled: win.revealMode !== "all" && win.revealTrigger === "module" && slot.key === win.revealTriggerMod
            onHoveredChanged: win.setRevealZoneHover("mod:" + slot.key, hovered)
        }
        TapHandler {
            enabled: win.revealMode !== "all" && win.revealClickPin && win.revealTrigger === "module" && slot.key === win.revealTriggerMod && !Ui.editMode
            acceptedButtons: Qt.MiddleButton
            onTapped: win.revealPinned = !win.revealPinned
        }
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            visible: !win.isBottom && Ui.editMode && slot.handleW > 0
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property bool moved: false
            property real sx: 0
            onPressed: e => { moved = false; sx = e.x }
            onPositionChanged: e => {
                if (!moved && Math.abs(e.x - sx) > 6) { moved = true; win.dragKey = slot.key }
                if (moved) { const p = mapToItem(null, e.x, e.y); win.dragX = p.x; win.dragY = p.y }
            }
            onReleased: e => {
                if (moved) { const p = mapToItem(null, e.x, e.y); win.dragKey = ""; win.moveModule(slot.key, slot.section, win.sectionAt(p.x), p.x) }
                else {
                    const p = slot.mapToItem(null, 0, 0)
                    Ui.selected = slot.isSelected ? null : { key: slot.key, section: slot.section, moduleKey: slot.moduleKey, barId: win.barId,
                                                             x: p.x, w: slot.width, y: p.y + slot.height, screen: win.screen }
                }
            }
        }
    }

    // ── a section = a row of modules ──
    component Section: Row {
        id: sec
        required property string name
        property var customKeys: null
        property bool insideSplitIsland: false
        property bool inSingleBar: false
        property real targetWidth: 0
        readonly property var keys: customKeys !== null ? customKeys : (win.cfg[name] || [])
        readonly property real contentW: {
            let w = 0
            for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); if (it) w += it.implicitWidth }
            return w
        }
        spacing: keys.length > 1 && targetWidth > 0 ? Math.max(14, (targetWidth - contentW) / (keys.length - 1)) : 14
        Repeater {
            id: rep
            model: sec.keys
            ModuleSlot {
                required property string modelData
                key: modelData
                section: sec.name
                insideSplitIsland: sec.insideSplitIsland
                inSingleBar: sec.inSingleBar
                anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            }
        }
    }

    // ── BOTTOM RULER MODE (Whisper 22px vernier calibration strip) ──────────────────────────────
    Item {
        id: rulerBar
        visible: win.isRuler
        anchors.fill: parent
        readonly property var mon: win.screen ? Hyprland.monitorFor(win.screen) : null

        Rectangle { anchors.fill: parent; color: Theme.hudScrim }

        // Continuous 1px top hairline + vernier calibration ticks + corner L-brackets
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "transparent"
                strokeColor: Theme.hudHairline
                strokeWidth: 1
                PathSvg {
                    path: {
                        const w = Math.round(rulerBar.width)
                        const h = Math.round(rulerBar.height)
                        if (w <= 0 || h <= 0) return ""
                        const parts = ["M0,0.5H" + w]
                        for (let x = 0; x <= w; x += 16) {
                            const major = (x % 64 === 0)
                            parts.push("M" + (x + 0.5) + ",0.5V" + (major ? 6 : 3))
                        }
                        // Left & right corner L-brackets
                        parts.push("M4.5," + (h - 9) + "V" + (h - 2.5) + "H13")
                        parts.push("M" + (w - 13) + "," + (h - 2.5) + "H" + (w - 4.5) + "V" + (h - 9))
                        return parts.join("")
                    }
                }
            }
        }

        // Left: HORIZON // 1PX
        Row {
            anchors.left: parent.left; anchors.leftMargin: 16
            anchors.bottom: parent.bottom; anchors.bottomMargin: 3
            spacing: 10
            Text { text: "HORIZON // 1PX"; color: Theme.signal; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.7 }
            Text { text: (win.screen ? win.screen.name : "OUT") + "  ·  " + Math.round(win.width) + "×" + Math.round(win.height); color: Theme.hudMuted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs }
        }

        // Center: compact pill inheriting top bar's chamfer / radius
        AdaptiveContainer {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            barId: "top"
            edge: "bottom"
            width: rulerCtr.implicitWidth + 18
            height: 16
            radius: Math.min(inh("cornerRadius", 4), 8)
            chamfer: Math.min(inh("chamferSize", 0), 5)
            panelOpacity: 0.78
            Row {
                id: rulerCtr
                anchors.centerIn: parent
                spacing: 8
                Text { text: (ShellState.bar("top").shape || "islands").toUpperCase(); color: Theme.textSecondary; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                Text { text: "//"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                Text { text: "WS " + (rulerBar.mon && rulerBar.mon.activeWorkspace ? rulerBar.mon.activeWorkspace.id : 1); color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
            }
        }

        // Right: SYS.DIAGNOSTIC + live XP / Y coordinates
        Row {
            anchors.right: parent.right; anchors.rightMargin: 16
            anchors.bottom: parent.bottom; anchors.bottomMargin: 3
            spacing: 10
            Text {
                text: NetworkService.connected ? "SYS.DIAGNOSTIC" : "[!] NET // OFFLINE"
                color: NetworkService.connected ? Theme.nominal : Theme.warning
                font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.7
            }
            Text {
                text: "XP " + (rulerBar.mon ? Math.round(rulerBar.mon.x) : 0) + " / Y " + Math.round(win.height)
                color: Theme.hudMuted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
            }
        }
    }

    // ── islands / frameless / split-module clusters ─────────────────────────────────────────────
    readonly property real pad: 10
    readonly property var minW: cfg.minWidths || ({ left: 0, center: 0, right: 0 })
    component SectionStrip: Item {
        id: strip
        required property string name
        property var clusters: []
        readonly property string _clusterJson: {
            const ks = win.cfg[name] || []
            const out = []
            let grp = null
            for (let i = 0; i < ks.length; i++) {
                const k = ks[i]
                if (win.isModSplit(name, k)) {
                    grp = null
                    out.push({ split: true, key: k, keys: [k] })
                } else {
                    if (!grp) { grp = { split: false, key: "", keys: [] }; out.push(grp) }
                    grp.keys.push(k)
                }
            }
            if (out.length === 0 && !win.isBottom && Ui.editMode) out.push({ split: false, key: "", keys: [] })
            return JSON.stringify(out)
        }
        on_ClusterJsonChanged: clusters = JSON.parse(_clusterJson)
        Component.onCompleted: clusters = JSON.parse(_clusterJson)

        readonly property bool pinned: win.isSectionPinned(name)
        readonly property real revealSlideDx: {
            if (pinned || win.revealMode === "all") return 0
            const inv = 1.0 - win.revealFrac
            if (win.revealOrigin === "center") return name === "left" ? 28 * inv : name === "right" ? -28 * inv : 0
            if (win.revealOrigin === "edge") return name === "left" ? -36 * inv : name === "right" ? 36 * inv : 0
            return 0
        }
        readonly property real revealSlideDy: (!pinned && win.revealMode !== "all" && win.revealOrigin === "slide-y")
            ? (win.isBottom ? 24 : -24) * (1.0 - win.revealFrac) : 0

        visible: !win.isRuler && !win.single && (pinned || win.revealFrac > 0.01) && ((win.cfg[name] || []).length > 0 || (!win.isBottom && Ui.editMode))
        opacity: pinned ? 1.0 : win.revealFrac
        transform: Translate { x: strip.revealSlideDx; y: strip.revealSlideDy }
        y: win.isBottom ? (win.height - height) : 0
        height: win.barH + win.rawInset + ((win.centerFlush && name === "center" && win.nmBehavior !== "static") ? win.nmExtDepth : 0)
        width: Math.max((clusters.length <= 1 ? (win.minW[name] || 0) : 0), clusterRow.implicitWidth, (!win.isBottom && Ui.editMode ? 72 : 0))

        HoverHandler {
            enabled: win.revealMode !== "all" && (strip.pinned ? win.revealTrigger === "pinned" : win.revealFrac > 0.05)
            onHoveredChanged: win.setRevealZoneHover("strip:" + strip.name, hovered)
        }
        TapHandler {
            enabled: win.revealMode !== "all" && win.revealClickPin && strip.pinned && !Ui.editMode
            acceptedButtons: Qt.MiddleButton
            onTapped: win.revealPinned = !win.revealPinned
        }

        Row {
            id: clusterRow
            spacing: win.islandGap
            height: parent.height
            x: strip.name === "center" ? Math.round((strip.width - implicitWidth) / 2) : 0

            Repeater {
                model: strip.clusters
                AdaptiveContainer {
                    id: cl
                    required property var modelData
                    readonly property bool isSplit: Boolean(modelData && modelData.split)
                    readonly property string splitKey: isSplit ? String(modelData.key || "") : ""
                    readonly property string splitMk: isSplit ? (win.barId + "." + strip.name + "." + splitKey) : ""
                    readonly property var ov: isSplit ? ((ShellState.layout.moduleOverrides || {})[splitMk] || {}) : ({})
                    readonly property string effAttach: {
                        if (isSplit && ov.attach && ov.attach !== "inherit") return ov.attach
                        if (win.centerFlush && strip.name === "center") return "notch"
                        if (win.attach === "flush") return "flush"
                        return "floating"
                    }
                    readonly property bool dockedEdge: effAttach === "flush" || effAttach === "notch"
                    readonly property bool isNotch: effAttach === "notch"
                    readonly property real liveNotchExtra: {
                        if (!isNotch) return 0
                        if (win.nmBehavior === "static") return win.rawInset
                        if (win.nmBehavior === "fold-in") return (win.rawInset + win.nmExtDepth * 0.6) * win.notchProgress
                        if (win.nmBehavior === "fold-away") return win.rawInset * (1.0 - win.notchProgress)
                        if (win.nmBehavior === "extend") return win.rawInset + win.nmExtDepth * 0.75 * win.notchProgress
                        return win.rawInset
                    }
                    readonly property bool showNotchExtraMods: isNotch && !isSplit && strip.name === "center" && win.nmModules.length > 0 && win.nmBehavior !== "static" && liveNotchExtra >= 12
                    readonly property real modPad: (isSplit && ov.padX !== undefined) ? Number(ov.padX)
                                                 : (isSplit && ov.shapeOverride === "parallelogram" ? 14 : win.pad)

                    edge: win.edge
                    barId: win.barId
                    moduleKey: isSplit ? splitMk : ""
                    height: isNotch ? (win.barH + liveNotchExtra) : win.barH
                    y: win.isBottom
                        ? (dockedEdge ? (strip.height - height) : (strip.height - height - win.rawInset))
                        : (dockedEdge ? 0 : win.rawInset)
                    width: Math.max(
                        (!isSplit && strip.clusters.length === 1) ? (win.minW[strip.name] || 0) : 0,
                        clSec.contentW + Math.max(0, clSec.keys.length - 1) * 14 + modPad * 2,
                        showNotchExtraMods ? (clNotchExtra.implicitWidth + modPad * 2) : 0,
                        (clSec.keys.length === 0 && !win.isBottom && Ui.editMode) ? 72 : 0
                    )
                    corners: dockedEdge ? win.flatEdgeCorners : null
                    chamfer: (isNotch && ((isSplit && ov.chamferSize === undefined && ov.cornerRadius === undefined) || (!isSplit && win.shape === "notch")))
                           ? Math.max(10, inh("chamferSize", 0))
                           : inh("chamferSize", 0)
                    fillMode: (!isSplit && win.shape === "frameless") ? "none"
                            : (isSplit && win.shape === "frameless" && ov.fill === undefined ? "none" : inh("fill", "solid"))
                    borderMode: (!isSplit && win.shape === "frameless") ? "none"
                              : (isSplit && win.shape === "frameless" && ov.border === undefined ? "none" : inh("border", "hairline"))

                    HoverHandler {
                        enabled: cl.isNotch && win.nmBehavior !== "static"
                        onHoveredChanged: win.notchHovered = hovered
                    }
                    TapHandler {
                        enabled: cl.isNotch && win.nmBehavior !== "static" && (win.nmTrigger === "click" || win.nmTrigger === "hover+click") && !Ui.editMode
                        acceptedButtons: Qt.MiddleButton
                        onTapped: win.notchPinned = !win.notchPinned
                    }

                    Section {
                        id: clSec
                        name: strip.name
                        customKeys: cl.modelData ? cl.modelData.keys : []
                        insideSplitIsland: cl.isSplit
                        x: (strip.name === "center" && !cl.isSplit && strip.clusters.length === 1)
                           ? Math.round((cl.width - width) / 2)
                           : cl.modPad
                        y: cl.isNotch ? (win.isBottom ? Math.round(cl.height - win.barH) : Math.round(Math.min(cl.liveNotchExtra, win.rawInset) / 2)) : 0
                        height: win.barH
                        targetWidth: (!cl.isSplit && strip.clusters.length === 1 && strip.name === "right") ? cl.width - cl.modPad * 2 : 0
                    }

                    // Extra revealed modules inside an extended center-flush notch
                    Row {
                        id: clNotchExtra
                        visible: cl.showNotchExtraMods
                        opacity: cl.showNotchExtraMods ? Math.min(1, (cl.liveNotchExtra - 10) / 10) : 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: win.isBottom ? 4 : (win.barH + 2)
                        height: Math.min(20, Math.max(0, cl.liveNotchExtra - 2))
                        spacing: 10
                        Repeater {
                            model: cl.showNotchExtraMods ? win.nmModules : []
                            ModuleSlot { required property string modelData; key: modelData; section: "notch0"
                                         anchors.verticalCenter: parent ? parent.verticalCenter : undefined }
                        }
                    }
                }
            }
        }
    }
    SectionStrip { id: leftBox; name: "left"; x: win.inset }
    SectionStrip { id: centerBox; name: "center"; x: Math.round((win.width - width) / 2) }
    SectionStrip { id: rightBox; name: "right"; x: Math.round(win.width - win.inset - width) }

    // ── pill / notch / full / bottom dock ───────────────────────────────────────────────────────
    AdaptiveContainer {
        id: singleBox
        readonly property bool dockedEdge: win.attach === "flush"
        visible: win.single
        edge: win.edge
        barId: win.barId
        x: (win.shape === "full" && dockedEdge) ? 0 : win.inset
        height: win.barH + win.notchDepth
        y: win.isBottom
            ? (dockedEdge ? (win.height - height) : (win.height - height - win.inset))
            : (dockedEdge ? 0 : win.inset)
        width: win.width - x * 2
        notches: win.notchList
        corners: dockedEdge ? win.flatEdgeCorners : null
        radius: (win.shape === "full" && dockedEdge) ? 0 : inh("cornerRadius", 8)
        borderMode: (win.isBottom && win.barMode === "dock") ? (inh("border", "double-bevel")) : inh("border", "hairline")

        HoverHandler {
            enabled: win.revealMode !== "all" && win.revealTrigger === "pinned"
            onHoveredChanged: win.setRevealZoneHover("single", hovered)
        }
        HoverHandler {
            enabled: win.shape === "notch" && win.nmBehavior !== "static"
            onHoveredChanged: win.notchHovered = hovered
        }

        Section {
            id: secL; name: "left"; inSingleBar: true; x: win.pad; height: win.barH
            readonly property bool pinned: win.isSectionPinned("left")
            visible: pinned || win.revealFrac > 0.01
            opacity: pinned ? 1.0 : win.revealFrac
            transform: Translate {
                x: (!secL.pinned && win.revealMode !== "all") ? ((win.revealOrigin === "edge" ? -28 : 24) * (1.0 - win.revealFrac)) : 0
                y: (!secL.pinned && win.revealMode !== "all" && win.revealOrigin === "slide-y") ? ((win.isBottom ? 16 : -16) * (1.0 - win.revealFrac)) : 0
            }
        }
        Section {
            id: secC; name: "center"; inSingleBar: true; x: (singleBox.width - width) / 2; height: win.barH
            readonly property bool pinned: win.isSectionPinned("center")
            visible: pinned || win.revealFrac > 0.01
            opacity: pinned ? 1.0 : win.revealFrac
        }
        Section {
            id: secR; name: "right"; inSingleBar: true; x: singleBox.width - width - win.pad; height: win.barH
            readonly property bool pinned: win.isSectionPinned("right")
            visible: pinned || win.revealFrac > 0.01
            opacity: pinned ? 1.0 : win.revealFrac
            transform: Translate {
                x: (!secR.pinned && win.revealMode !== "all") ? ((win.revealOrigin === "edge" ? 28 : -24) * (1.0 - win.revealFrac)) : 0
                y: (!secR.pinned && win.revealMode !== "all" && win.revealOrigin === "slide-y") ? ((win.isBottom ? 16 : -16) * (1.0 - win.revealFrac)) : 0
            }
        }

        // Subtle clickable notch morph handle along the center edge when notchMotion is active
        Rectangle {
            visible: win.shape === "notch" && win.nmBehavior !== "static" && !Ui.editMode
            anchors.horizontalCenter: parent.horizontalCenter
            y: win.isBottom ? (1 - singleBox.topDepth) : (win.barH + win.notchDepth - 4)
            width: 34; height: 3; radius: 1.5
            color: win.notchPinned ? Theme.signal : (notchHandleMa.containsMouse ? Theme.text : Theme.hairline)
            opacity: win.notchPinned || notchHandleMa.containsMouse ? 0.95 : 0.65
            MouseArea {
                id: notchHandleMa
                anchors.fill: parent; anchors.margins: -6
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (win.notchPinned) { win.notchPinned = false; win.notchHoverOpen = false }
                    else win.notchPinned = true
                }
            }
        }

        // Optional tactical HazardBar divider accents in bottom dock mode
        HazardBar {
            visible: win.isBottom && win.barMode === "dock" && singleBox.width > 420
            x: secL.x + secL.width + 10
            anchors.verticalCenter: secL.verticalCenter
            width: 24; height: 6; stripeWidth: 3; stripeGap: 3; variant: "signal"; intensity: 0.7
        }

        // modules placed inside notch tabs (inverted upward automatically on bottom edge; gated on live depth)
        Repeater {
            model: win.notchList
            Item {
                id: tabWrap
                required property var modelData
                required property int index
                readonly property var keys: {
                    const out = []
                    const base = Array.isArray(modelData.modules) ? modelData.modules : []
                    for (const k of base) if (out.indexOf(k) < 0) out.push(k)
                    if (index === 0) {
                        for (const k of win.nmModules) if (out.indexOf(k) < 0) out.push(k)
                    }
                    return out
                }
                readonly property real liveD: Number(modelData.depth) || 0
                readonly property real cx: modelData.pos > 1 ? modelData.pos : modelData.pos * singleBox.width
                visible: keys.length > 0 && liveD > 4
                clip: true
                x: Math.round(cx - tabRow.implicitWidth / 2)
                y: win.isBottom
                    ? Math.max(0, (liveD - height) / 2) + 1 - singleBox.topDepth
                    : win.barH + Math.max(0, (liveD - height) / 2) - 1
                width: tabRow.implicitWidth
                height: Math.min(22, Math.max(0, liveD - 2))
                opacity: Math.min(1, Math.max(0, (liveD - 6) / 10))
                Row {
                    id: tabRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Repeater {
                        model: tabWrap.visible ? tabWrap.keys : []
                        ModuleSlot { required property string modelData; key: modelData; section: "notch" + tabWrap.index
                                     anchors.verticalCenter: parent ? parent.verticalCenter : undefined }
                    }
                }
            }
        }
    }

    // ── edit-mode overlays: dashed drop zones with labels + drag ghost (top bar) ──
    component DropZone: Item {
        id: dz
        required property Item target
        required property string label
        readonly property point p: { target.x; target.y; target.width; win.width; win.shape; win.attach; return target.mapToItem(win.contentItem, 0, 0) }
        visible: !win.isBottom && Ui.editMode && target.visible
        x: p.x - 4; y: p.y - 4; width: target.width + 8; height: target.height + 8
        readonly property bool hot: win.dragKey !== "" && win.sectionAt(win.dragX) === label.toLowerCase()
        Shape {
            anchors.fill: parent
            ShapePath {
                fillColor: dz.hot ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.08) : "transparent"
                strokeColor: dz.hot ? Theme.signal : Theme.muted; strokeWidth: 1
                strokeStyle: ShapePath.DashLine; dashPattern: [4, 3]
                startX: 0; startY: 0
                PathLine { x: dz.width; y: 0 } PathLine { x: dz.width; y: dz.height } PathLine { x: 0; y: dz.height } PathLine { x: 0; y: 0 }
            }
        }
        Text { x: 4; y: dz.height + 3; text: dz.label; color: dz.hot ? Theme.signal : Theme.muted
               font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 1 }
    }
    DropZone { target: win.single ? secL : leftBox; label: "LEFT" }
    DropZone { target: win.single ? secC : centerBox; label: "CENTER" }
    DropZone { target: win.single ? secR : rightBox; label: "RIGHT" }
    Rectangle {
        visible: !win.isBottom && win.dragKey !== ""
        x: win.dragX - width / 2; y: win.dragY - height / 2
        width: ghost.implicitWidth + 14; height: 18
        color: Theme.signal
        Text { id: ghost; anchors.centerIn: parent; text: ":: " + win.dragKey.toUpperCase(); color: Theme.base
               font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold }
    }
}
