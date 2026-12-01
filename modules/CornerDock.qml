pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "./bar/BarGeometry.js" as BarGeometry
import "../components/CornerGeometry.js" as CornerGeometry
import qs.modules.bar

// CornerDock — four morphed corner pods ("tl", "tr", "bl", "br") per screen.
// 1 module -> diagonal/curved/chamfered corner gusset; 2+ modules -> dynamic L-elbow hugging both edges.
Scope {
    id: scope
    property var screen: null

    component CornerPod: PanelWindow {
        id: pod
        required property string cornerId
        readonly property bool isRight: cornerId === "tr" || cornerId === "br"
        readonly property bool isBottom: cornerId === "bl" || cornerId === "br"
        readonly property string barId: "corner." + cornerId
        readonly property string edge: isBottom ? "bottom" : "top"
        readonly property bool vertical: false
        readonly property bool isCorner: true
        readonly property bool compactPressure: true
        readonly property string density: ShellState.barValue("top", "density") || "compact"
        readonly property string shape: ShellState.barValue("top", "shape") || "islands"
        readonly property string attach: ShellState.bar(cornerId.indexOf("b") >= 0 ? "bottom" : "top").attach || "floating"
        readonly property real barH: 32
        readonly property real rawInset: Math.max(0, BarGeometry.numberOr(ShellState.bar("top").gapsOut, 6))
        readonly property var keys: (ShellState.layout.corners || {})[cornerId] || []
        readonly property bool lMode: keys.length >= 3

        readonly property bool topFlush: ShellState.bezelMerged || ShellState.bar("top").attach === "flush" || ShellState.bar("top").shape === "full"
        readonly property real edgeGap: topFlush ? (ShellState.bezelWidth > 0 ? ShellState.bezelWidth : 0) : rawInset
        readonly property real screenOriginX: screen ? (isRight ? screen.width - width - edgeGap : edgeGap) : 0
        readonly property real screenOriginY: screen ? (isBottom ? screen.height - height - edgeGap : edgeGap) : 0

        property string bentoView: ""
        property real bentoAnchorX: isRight && screen ? screen.width - 40 : 40
        property bool drawerOpen: false
        signal settingsRequested()
        onSettingsRequested: Ui.settingsOpen = !Ui.settingsOpen
        function toggleBento(v) { bentoView = bentoView === (v || "home") ? "" : (v || "home") }
        function openBento(v) { bentoView = v || "home" }

        readonly property var registry: ({
            workspaces: "bar/WorkspacesModule.qml", clock: "bar/ClockModule.qml", net: "bar/NetModule.qml",
            volume: "bar/VolumeModule.qml", sysstatus: "bar/SysStatusModule.qml", cpumem: "bar/CpuMemModule.qml",
            settings: "bar/SettingsModule.qml", cpumeter: "bar/CpuMeterModule.qml", memmeter: "bar/MemMeterModule.qml",
            audiometer: "bar/AudioMeterModule.qml", barcode: "bar/BarcodeModule.qml", visualizer: "bar/VisualizerModule.qml",
            notifications: "bar/NotificationsModule.qml", tray: "bar/TrayModule.qml", layout: "bar/LayoutModule.qml",
            herdr: "bar/HerdrModule.qml", updates: "bar/UpdatesModule.qml", shot: "bar/ShotModule.qml",
            record: "bar/RecordModule.qml", bento: "bar/BentoModule.qml", expander: "bar/ExpanderModule.qml"
        })
        function resolveModuleSource(k) {
            if (!k) return ""
            if (registry[k]) return registry[k]
            if (ShellState.isExpanderKey(k)) return "bar/ExpanderModule.qml"
            return ""
        }

        Loader { id: bentoLoader }
        onBentoViewChanged: {
            if (bentoView && !bentoLoader.item) bentoLoader.setSource("BentoControlCenter.qml", { bar: pod })
            else if (!bentoView) bentoLoader.source = ""
        }

        readonly property var topBarCfg: ShellState.bar("top")
        readonly property bool concaveBar: (topBarCfg.notches || []).some(n => n && n.curve === "concave")
        readonly property var morphSpec: CornerGeometry.cornerMorphSpec(cornerId, keys.length, {
            radius: Number(ShellState.barValue("top", "cornerRadius")) || 0,
            chamfer: Number(ShellState.barValue("top", "chamferSize")) || 0,
            chamferAngle: Number(ShellState.barValue("top", "chamferAngle")) || 45,
            flush: topFlush,
            concave: concaveBar,
            bezelChamfer: ShellState.bezelWidth > 0 ? ShellState.bezelInnerChamfer : 0,
            bezelRadius: ShellState.bezelWidth > 0 ? ShellState.bezelInnerRadius : 0
        })

        readonly property string fillMode: ShellState.barValue("top", "fill") || "solid"
        readonly property string borderMode: ShellState.barValue("top", "border") || "hairline"
        readonly property real panelOpacity: Number(ShellState.barValue("top", "opacity")) || 0.94
        readonly property real borderSize: Math.max(1, Number(ShellState.barValue("top", "borderSize")) || 1)
        readonly property color fillColor: fillMode === "glass"
            ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(Math.min(panelOpacity, 0.78), Theme.glassFloor))
            : Theme.fill(fillMode, panelOpacity)
        readonly property color lineColor: borderMode === "accent" || borderMode === "glow" ? Theme.signal : Theme.hairline

        readonly property real armH: Math.max(36, Math.max(hRow.implicitHeight, hubBox.implicitHeight) + 14)
        readonly property real armW: Math.max(44, Math.max(vCol.implicitWidth, hubBox.implicitWidth) + 16)
        readonly property real padCut: (morphSpec.mode === "chamfer" || morphSpec.mode === "cut") ? 14 : 12

        visible: ShellState.barGeometryReady && keys.length > 0
        screen: scope.screen
        anchors {
            top: !isBottom; bottom: isBottom
            left: !isRight; right: isRight
        }
        margins {
            top: !isBottom ? edgeGap : 0
            bottom: isBottom ? edgeGap : 0
            left: !isRight ? edgeGap : 0
            right: isRight ? edgeGap : 0
        }
        implicitWidth: Math.ceil(lMode ? (armW + hRow.implicitWidth + 18) : (singleBox.implicitWidth + padCut * 2))
        implicitHeight: Math.ceil(lMode ? (armH + vCol.implicitHeight + 16) : (singleBox.implicitHeight + 16))
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-corner-" + cornerId
        WlrLayershell.layer: WlrLayer.Top

        function syncCornerReport() {
            const k = (scope.screen ? scope.screen.name : "") + ":" + cornerId
            if (visible && keys.length > 0) Ui.reportCornerSize(k, width + edgeGap, height + edgeGap)
            else Ui.reportCornerSize(k, 0, 0)
        }
        onVisibleChanged: Qt.callLater(syncCornerReport)
        onWidthChanged: Qt.callLater(syncCornerReport)
        onHeightChanged: Qt.callLater(syncCornerReport)
        Component.onCompleted: Qt.callLater(syncCornerReport)
        Component.onDestruction: Ui.reportCornerSize((scope.screen ? scope.screen.name : "") + ":" + cornerId, 0, 0)

        readonly property string pathMain: CornerGeometry.cornerPath(width, height, Object.assign({
            inset: borderSize / 2,
            armX: armW,
            armY: armH
        }, morphSpec))

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: pod.borderMode === "none" ? pod.fillColor : pod.fillColor
                strokeColor: pod.borderMode === "none" ? "transparent" : pod.lineColor
                strokeWidth: pod.borderMode === "none" ? 0 : pod.borderSize
                joinStyle: ShapePath.MiterJoin
                PathSvg { path: pod.keys.length > 0 ? pod.pathMain : "" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: pod.borderMode === "double-bevel" ? Qt.rgba(pod.lineColor.r, pod.lineColor.g, pod.lineColor.b, 0.65) : "transparent"
                strokeWidth: 1
                PathSvg {
                    path: pod.borderMode === "double-bevel" ? CornerGeometry.cornerPath(pod.width, pod.height, Object.assign({
                        inset: pod.borderSize + 2.5, armX: pod.armW, armY: pod.armH
                    }, pod.morphSpec)) : ""
                }
            }
        }

        // 1-2 module compact corner gusset layout (zero empty vertical stubs)
        Row {
            id: singleBox
            visible: !pod.lMode && pod.keys.length > 0
            spacing: 6
            x: pod.isRight ? Math.round((pod.width - width) / 2 + 2) : Math.round((pod.width - width) / 2 - 2)
            y: pod.isBottom ? Math.round((pod.height - height) / 2 + 2) : Math.round((pod.height - height) / 2 - 2)
            Repeater {
                model: !pod.lMode ? pod.keys : []
                BarModuleSlot { required property string modelData; barWin: pod; key: modelData; section: pod.cornerId; anchors.verticalCenter: parent ? parent.verticalCenter : undefined }
            }
        }

        // Multi-module L-elbow layout: first module at vertex, odd along horizontal arm, even along vertical arm
        Item {
            id: hubBox
            visible: pod.lMode
            x: pod.isRight ? (pod.width - pod.armW + Math.round((pod.armW - width) / 2)) : Math.round((pod.armW - width) / 2)
            y: pod.isBottom ? (pod.height - pod.armH + Math.round((pod.armH - height) / 2)) : Math.round((pod.armH - height) / 2)
            implicitWidth: hubSlot.implicitWidth
            implicitHeight: hubSlot.implicitHeight
            BarModuleSlot {
                id: hubSlot
                barWin: pod
                key: pod.lMode ? pod.keys[0] : ""
                section: pod.cornerId
            }
        }
        Row {
            id: hRow
            visible: pod.lMode
            spacing: 6
            x: pod.isRight ? 8 : (pod.armW + 6)
            y: pod.isBottom ? (pod.height - Math.round((pod.armH + height) / 2)) : Math.round((pod.armH - height) / 2)
            Repeater {
                model: pod.lMode ? pod.keys.filter((_, i) => i > 0 && i % 2 === 1) : []
                BarModuleSlot { required property string modelData; barWin: pod; key: modelData; section: pod.cornerId; anchors.verticalCenter: parent ? parent.verticalCenter : undefined }
            }
        }
        Column {
            id: vCol
            visible: pod.lMode
            spacing: 6
            x: pod.isRight ? (pod.width - Math.round((pod.armW + width) / 2)) : Math.round((pod.armW - width) / 2)
            y: pod.isBottom ? 6 : (pod.armH + 6)
            Repeater {
                model: pod.lMode ? pod.keys.filter((_, i) => i > 0 && i % 2 === 0) : []
                BarModuleSlot { required property string modelData; barWin: pod; key: modelData; section: pod.cornerId; anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined }
            }
        }
    }

    CornerPod { cornerId: "tl" }
    CornerPod { cornerId: "tr" }
    CornerPod { cornerId: "bl" }
    CornerPod { cornerId: "br" }
}
