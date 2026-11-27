pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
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
    readonly property var notchList: (single && shape === "notch") ? (cfg.notches || []) : []
    readonly property real notchDepth: notchList.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0)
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
    implicitHeight: isRuler ? barH : (edgeGap + barH + effectiveExtraH + notchDepth + 2 + (!isBottom && Ui.editMode ? 30 : 0))
    exclusiveZone: (!activeBar || cfg.exclusiveZone === false) ? 0 : (isRuler ? barH : edgeGap + barH + effectiveExtraH)
    color: "transparent"
    WlrLayershell.namespace: isBottom ? "chameleon-bottom-bar" : "chameleon-bar"
    WlrLayershell.layer: WlrLayer.Top

    // only the drawn boxes take input; the rest of the strip is click-through (whole strip in edit mode on top bar)
    property Region normalMask: Region {
        Region { item: win.isRuler ? rulerBar : null }
        Region { item: !win.isRuler && win.single ? singleBox : null }
        Region { item: !win.isRuler && !win.single ? leftBox : null }
        Region { item: !win.isRuler && !win.single ? centerBox : null }
        Region { item: !win.isRuler && !win.single ? rightBox : null }
    }
    mask: (!isBottom && Ui.editMode) ? null : normalMask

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
        tray: "bar/TrayModule.qml"
    })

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
            source: win.registry[slot.key] || ""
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

        visible: !win.isRuler && !win.single && ((win.cfg[name] || []).length > 0 || (!win.isBottom && Ui.editMode))
        y: win.isBottom ? (win.height - height) : 0
        height: win.barH + win.rawInset
        width: Math.max((clusters.length <= 1 ? (win.minW[name] || 0) : 0), clusterRow.implicitWidth, (!win.isBottom && Ui.editMode ? 72 : 0))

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
                    readonly property real modPad: (isSplit && ov.padX !== undefined) ? Number(ov.padX)
                                                 : (isSplit && ov.shapeOverride === "parallelogram" ? 14 : win.pad)

                    edge: win.edge
                    barId: win.barId
                    moduleKey: isSplit ? splitMk : ""
                    height: isNotch ? (win.barH + win.rawInset) : win.barH
                    y: win.isBottom
                        ? (dockedEdge ? (strip.height - height) : 0)
                        : (dockedEdge ? 0 : win.rawInset)
                    width: Math.max(
                        (!isSplit && strip.clusters.length === 1) ? (win.minW[strip.name] || 0) : 0,
                        clSec.contentW + Math.max(0, clSec.keys.length - 1) * 14 + modPad * 2,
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

                    Section {
                        id: clSec
                        name: strip.name
                        customKeys: cl.modelData ? cl.modelData.keys : []
                        insideSplitIsland: cl.isSplit
                        x: (strip.name === "center" && !cl.isSplit && strip.clusters.length === 1)
                           ? Math.round((cl.width - width) / 2)
                           : cl.modPad
                        y: cl.isNotch ? Math.round(win.rawInset / 2) : 0
                        height: win.barH
                        targetWidth: (!cl.isSplit && strip.clusters.length === 1 && strip.name === "right") ? cl.width - cl.modPad * 2 : 0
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

        Section { id: secL; name: "left";   inSingleBar: true; x: win.pad;                           height: win.barH }
        Section { id: secC; name: "center"; inSingleBar: true; x: (singleBox.width - width) / 2;     height: win.barH }
        Section { id: secR; name: "right";  inSingleBar: true; x: singleBox.width - width - win.pad; height: win.barH }

        // Optional tactical HazardBar divider accents in bottom dock mode
        HazardBar {
            visible: win.isBottom && win.barMode === "dock" && singleBox.width > 420
            x: secL.x + secL.width + 10
            anchors.verticalCenter: secL.verticalCenter
            width: 24; height: 6; stripeWidth: 3; stripeGap: 3; variant: "signal"; intensity: 0.7
        }

        // modules placed inside notch tabs (inverted upward automatically on bottom edge)
        Repeater {
            model: win.notchList
            Row {
                id: tabRow
                required property var modelData
                required property int index
                readonly property var keys: modelData.modules || []
                readonly property real cx: modelData.pos > 1 ? modelData.pos : modelData.pos * singleBox.width
                visible: keys.length > 0
                x: cx - width / 2
                y: win.isBottom
                    ? Math.max(0, (modelData.depth - height) / 2) + 2 - singleBox.topDepth
                    : win.barH + Math.max(0, (modelData.depth - height) / 2) - 2
                height: Math.min(20, modelData.depth)
                spacing: 10
                Repeater {
                    model: tabRow.keys
                    ModuleSlot { required property string modelData; key: modelData; section: "notch" + tabRow.index
                                 anchors.verticalCenter: parent ? parent.verticalCenter : undefined }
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
