pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.bar   // registers the folder so modules loaded by URL find BarLabel / Module

// DynamicBar — one top bar per screen, in any topology:
//   islands   three separate boxes (Left / Center / Right)            ← minimal preset (Figma slice 01)
//   frameless same positions, no backgrounds
//   pill      one inset box
//   notch     one inset box with tabs hanging below (layout.notches)  ← cockpit preset (Figma slice 06)
//   full      edge-to-edge strip
// Everything reads ShellState live, so a change in SYS.CFG reshapes the bar on the next frame.
PanelWindow {
    id: win

    property string barId: "top"
    readonly property var cfg: ShellState.bar(barId)
    readonly property string outputName: screen ? screen.name : ""
    readonly property var sp: ShellState.screenProfile(outputName)
    readonly property string shape: sp.barShape || cfg.shape || "islands"
    // Edge attachment freedom for any layout: "floating" | "flush" | "center-flush"
    readonly property string attach: cfg.attach || (shape === "full" ? "flush" : "floating")
    readonly property bool centerFlush: attach === "center-flush"
    readonly property bool single: !centerFlush && (shape === "pill" || shape === "notch" || shape === "full")
    readonly property real rawInset: cfg.gapsOut !== undefined ? cfg.gapsOut : 6
    readonly property real inset: (shape === "full" && attach === "flush") ? 0 : rawInset
    readonly property real topGap: attach === "flush" ? 0 : inset
    readonly property real barH: cfg.height || 30
    readonly property var notchList: (single && shape === "notch") ? (cfg.notches || []) : []
    readonly property real notchDepth: notchList.reduce((m, n) => Math.max(m, n.depth || 0), 0)
    readonly property var flatTopCorners: ({ tl: { radius: 0, chamfer: 0 }, tr: { radius: 0, chamfer: 0 } })
    readonly property string density: ShellState.barValue(barId, "density") || "compact"

    property bool drawerOpen: false
    // the drawer loads only while open, by URL so a broken service can't take down the bar
    Loader {
        id: drawer
        onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: drawer failed to load"); win.drawerOpen = false }
    }
    onDrawerOpenChanged: { if (drawerOpen) { connOpen = false; mixerOpen = false } drawerOpen ? drawer.setSource("TacticalIsland.qml", { bar: win }) : drawer.source = "" }

    // Antigravity's drawers (CHAM-9 / CHAM-10): NET opens connections, VOL opens the mixer. One drawer at a time.
    property bool connOpen: false
    property bool mixerOpen: false
    Loader { id: connLoader; onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: connections drawer failed"); win.connOpen = false } }
    Loader { id: mixerLoader; onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: mixer drawer failed"); win.mixerOpen = false } }
    onConnOpenChanged: { if (connOpen) { drawerOpen = false; mixerOpen = false } connOpen ? connLoader.setSource("ConnectionsDrawer.qml", { bar: win }) : connLoader.source = "" }
    onMixerOpenChanged: { if (mixerOpen) { drawerOpen = false; connOpen = false } mixerOpen ? mixerLoader.setSource("MixerDrawer.qml", { bar: win }) : mixerLoader.source = "" }

    signal settingsRequested()
    onSettingsRequested: Ui.settingsOpen = !Ui.settingsOpen

    visible: cfg.enabled !== false
    anchors { top: true; left: true; right: true }
    implicitHeight: topGap + barH + notchDepth + 2 + (Ui.editMode ? 30 : 0)
    exclusiveZone: cfg.exclusiveZone === false ? 0 : topGap + barH
    color: "transparent"
    WlrLayershell.namespace: "chameleon-bar"
    WlrLayershell.layer: WlrLayer.Top

    // only the drawn boxes take input; the rest of the strip is click-through (whole strip in edit mode)
    property Region normalMask: Region {
        Region { item: win.single ? singleBox : null }
        Region { item: win.single ? null : leftBox }
        Region { item: win.single ? null : centerBox }
        Region { item: win.single ? null : rightBox }
    }
    mask: Ui.editMode ? null : normalMask

    // ── edit mode: move a module (keeps its per-module overrides by renaming the override key) ──
    function sectionItem(name) {
        if (win.single) return name === "left" ? secL : name === "center" ? secC : secR
        return name === "left" ? leftBox.sectionItem : name === "center" ? centerBox.sectionItem : rightBox.sectionItem
    }
    function sectionAt(sceneX) {
        let best = "right", bestD = 1e9
        for (const n of ["left", "center", "right"]) {
            const it = win.single ? sectionItem(n) : (n === "left" ? leftBox : n === "center" ? centerBox : rightBox)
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
        const secIt = sectionItem(to)
        let idx = 0
        for (let c = 0; c < secIt.children.length; c++) {
            const ch = secIt.children[c]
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
        cpumeter: "bar/CpuMeterModule.qml", memmeter: "bar/MemMeterModule.qml",     // Antigravity (CHAM-7)
        audiometer: "bar/AudioMeterModule.qml", barcode: "bar/BarcodeModule.qml",
        visualizer: "bar/VisualizerModule.qml",
        notifications: "bar/NotificationsModule.qml"
    })

    // ── one module, loaded in isolation; gets its own box only if it has a per-module shape/fill override
    component ModuleSlot: Item {
        id: slot
        required property string key
        required property string section
        readonly property string moduleKey: win.barId + "." + section + "." + key
        readonly property var ov: (ShellState.layout.moduleOverrides || {})[moduleKey] || {}
        readonly property bool boxed: ["fill", "border", "borderSize", "borderColor", "chamferSize", "chamferAngle", "cornerRadius", "opacity"].some(k => ov[k] !== undefined)
        readonly property string dens: ov.density || win.density
        readonly property real pad: boxed ? 8 : 0
        readonly property real handleW: Ui.editMode && section.indexOf("notch") !== 0 ? 12 : 0
        readonly property bool isSelected: Ui.selected !== null && Ui.selected.moduleKey === moduleKey && Ui.selected.barId === win.barId
        opacity: win.dragKey === key ? 0.35 : 1
        implicitWidth: (loader.item ? loader.item.implicitWidth : 0) + pad * 2 + handleW
        implicitHeight: Math.max(20, (loader.item ? loader.item.implicitHeight : 0) + (boxed ? 4 : 0))

        AdaptiveContainer {
            anchors.fill: parent
            visible: slot.boxed
            barId: win.barId
            moduleKey: slot.moduleKey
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
            }
        }
        // edit mode: tap = select (opens the inspector), drag = move between Left / Center / Right
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            visible: Ui.editMode && slot.handleW > 0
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

    // ── a section = a row of modules; spreads them out when its box is wider than its content
    component Section: Row {
        id: sec
        required property string name
        property real targetWidth: 0
        readonly property var keys: win.cfg[name] || []
        readonly property real contentW: {
            let w = 0
            for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); if (it) w += it.implicitWidth }
            return w
        }
        spacing: keys.length > 1 && targetWidth > 0 ? Math.max(14, (targetWidth - contentW) / (keys.length - 1)) : 14
        Repeater {
            id: rep
            model: sec.keys
            ModuleSlot { required property string modelData; key: modelData; section: sec.name; anchors.verticalCenter: parent ? parent.verticalCenter : undefined }
        }
    }

    // ── islands / frameless ─────────────────────────────────────────────────────────────────────
    readonly property real pad: 10
    readonly property var minW: cfg.minWidths || ({ left: 0, center: 0, right: 0 })
    component Island: AdaptiveContainer {
        id: isl
        required property string name
        readonly property alias sectionItem: sec
        readonly property bool dockedTop: win.attach === "flush" || (win.centerFlush && name === "center")
        readonly property bool centerNotch: win.centerFlush && name === "center"
        barId: win.barId
        visible: !win.single && ((win.cfg[name] || []).length > 0 || Ui.editMode)
        y: dockedTop ? 0 : win.inset
        height: centerNotch ? (win.barH + win.inset) : win.barH
        width: Math.max(win.minW[name] || 0, sec.contentW + Math.max(0, sec.keys.length - 1) * 14 + win.pad * 2)
        corners: dockedTop ? win.flatTopCorners : null
        chamfer: (centerNotch && win.shape === "notch") ? Math.max(10, inh("chamferSize", 0)) : inh("chamferSize", 0)
        fillMode: win.shape === "frameless" ? "none" : inh("fill", "solid")
        borderMode: win.shape === "frameless" ? "none" : inh("border", "hairline")
        Section {
            id: sec
            name: isl.name
            x: win.pad
            y: isl.centerNotch ? Math.round(win.inset / 2) : 0
            height: win.barH
            targetWidth: isl.name === "right" ? isl.width - win.pad * 2 : 0
        }
    }
    Island { id: leftBox; name: "left"; x: win.inset }
    Island { id: centerBox; name: "center"; x: (win.width - width) / 2
             Component.onCompleted: sectionItem.x = Qt.binding(() => (width - sectionItem.width) / 2) }
    Island { id: rightBox; name: "right"; x: win.width - win.inset - width }

    // ── pill / notch / full ─────────────────────────────────────────────────────────────────────
    AdaptiveContainer {
        id: singleBox
        readonly property bool dockedTop: win.attach === "flush"
        visible: win.single
        barId: win.barId
        x: (win.shape === "full" && dockedTop) ? 0 : win.inset
        y: dockedTop ? 0 : win.inset
        width: win.width - x * 2
        height: win.barH + win.notchDepth
        notches: win.notchList
        corners: dockedTop ? win.flatTopCorners : null
        radius: (win.shape === "full" && dockedTop) ? 0 : inh("cornerRadius", 8)
        Section { id: secL; name: "left";   x: win.pad;                                   height: win.barH }
        Section { id: secC; name: "center"; x: (singleBox.width - width) / 2;             height: win.barH }
        Section { id: secR; name: "right";  x: singleBox.width - width - win.pad;         height: win.barH }

        // modules placed inside notch tabs: notches[i].modules = ["cpumeter"] (concept 01).
        // Module key = "<bar>.notch<i>.<name>"; centered in the tab's flat part.
        Repeater {
            model: win.notchList
            Row {
                id: tabRow
                required property var modelData
                required property int index
                readonly property var keys: modelData.modules || []
                readonly property real cx: modelData.pos > 1 ? modelData.pos : modelData.pos * singleBox.width
                visible: keys.length > 0 && (modelData.edge || "bottom") === "bottom"
                x: cx - width / 2
                y: win.barH + Math.max(0, (modelData.depth - height) / 2) - 2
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

    // ── edit-mode overlays: dashed drop zones with labels + drag ghost ──
    component DropZone: Item {
        id: dz
        required property Item target
        required property string label
        readonly property point p: { target.x; target.y; target.width; win.width; win.shape; win.attach; return target.mapToItem(win.contentItem, 0, 0) }
        visible: Ui.editMode && target.visible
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
        visible: win.dragKey !== ""
        x: win.dragX - width / 2; y: win.dragY - height / 2
        width: ghost.implicitWidth + 14; height: 18
        color: Theme.signal
        Text { id: ghost; anchors.centerIn: parent; text: ":: " + win.dragKey.toUpperCase(); color: Theme.base
               font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold }
    }
}
