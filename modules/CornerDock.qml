pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "./bar/BarGeometry.js" as BarGeometry
import "./bar/ModuleCatalog.js" as Catalog
import "../components/CornerShapes.js" as Shapes
import qs.modules.bar

// CornerDock — four corner pieces ("tl", "tr", "bl", "br") per screen, each one of four shapes (components/CornerShapes.js):
// a quarter circle, a bracket along both edges, a cut plate, or an island of its own. One module is the hub and shows its large
// face, the rest are small buttons. A piece grows out of the screen's edge, or out of the screen frame as one outline.
Scope {
    id: scope
    property var screen: null

    component CornerPod: PanelWindow {
        id: pod
        required property string cornerId
        readonly property bool isRight: cornerId === "tr" || cornerId === "br"
        readonly property bool isBottom: cornerId === "bl" || cornerId === "br"
        readonly property string edge: isBottom ? "bottom" : "top"
        readonly property bool vertical: false
        readonly property bool isCorner: true
        readonly property bool compactPressure: true
        readonly property string density: ShellState.barValue("top", "density") || "compact"
        readonly property string shape: ShellState.barValue("top", "shape") || "islands"
        readonly property string attach: ShellState.bar(cornerId.indexOf("b") >= 0 ? "bottom" : "top").attach || "floating"
        readonly property real barH: 32
        readonly property real rawInset: Math.max(0, BarGeometry.numberOr(ShellState.bar("top").gapsOut, 6))
        // consumed by Module.hostInfo(); the pod hugs its corner, so only the popup anchor matters
        readonly property real inset: 0
        readonly property var keys: (ShellState.layout.corners || {})[cornerId] || []
        readonly property string kind: Shapes.kindOf(cornerStyle.style, ShellState.cutCorners)
        readonly property var cornerStyle: (ShellState.layout.cornerStyles || {})[cornerId] || ({})
        readonly property bool bezelOn: ShellState.bezelWidth > 0
        readonly property string vBarId: isBottom ? "bottom" : "top"
        readonly property string barId: vBarId
        // on a screen frame the piece is a part of it: the same fill and line, and it starts under the frame's own edge
        readonly property bool bezelFusedCorner: bezelOn && kind !== "island"
        readonly property bool bezelMerged: bezelFusedCorner
        readonly property real marginX: bezelOn ? (isRight ? ShellState.bezelRight : ShellState.bezelLeft) : 0
        readonly property real marginY: bezelOn ? (isBottom ? ShellState.bezelRimBottom : ShellState.bezelRimTop) : 0
        readonly property real edgeGap: marginX
        readonly property real screenOriginX: screen ? (isRight ? screen.width - podW - marginX : marginX) : 0
        readonly property real screenOriginY: screen ? (isBottom ? screen.height - podH - marginY : marginY) : 0

        property string bentoView: ""
        property real bentoAnchorX: isRight && screen ? screen.width - 40 : 40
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
        Timer { id: bentoSwap; interval: 80; onTriggered: if (pod.bentoView && !bentoLoader.item) bentoLoader.setSource("BentoControlCenter.qml", { bar: pod, keyboardOpened: pod.bentoKeyboardOpened }) }
        function openBento(v) { if (bentoPanel && bentoPanel.closing) bentoPanel.cancelClose(); bentoView = v || "home" }
        function resolveModuleSource(k) { return Catalog.resolveModuleSource(k) }

        Loader { id: bentoLoader; onStatusChanged: if (status === Loader.Error) pod.bentoView = "" }
        onBentoViewChanged: {
            if (bentoView) { Ui.islandPopup = ""; Ui.barKeys = "" }
            if (bentoView && !bentoLoader.item) bentoSwap.restart()
            else if (!bentoView) { bentoSwap.stop(); bentoLoader.source = "" }
        }

        readonly property alias plan: pieces.plan
        readonly property alias hub: pieces.hub
        readonly property alias cells: pieces.cells
        readonly property var outline: Shapes.paths(plan, cornerId, bezelFusedCorner && fillMode !== "glass" ? 3 : 0, 0)
        readonly property var bands: Shapes.bands(plan, cornerId, 8)
        readonly property bool shown: keys.length > 0 && hub >= 0
        readonly property string pathMain: shown ? outline.plate : ""
        readonly property string pathEdge: shown ? outline.edge : ""
        readonly property var line: Theme.barPopoutStroke(pod, null)
        readonly property string fillMode: bezelFusedCorner ? ShellState.bezelFinish.fill : (ShellState.barValue("top", "fill") || "solid")
        readonly property string borderMode: bezelFusedCorner ? ShellState.bezelFinish.border : (ShellState.barValue("top", "border") || "hairline")
        readonly property real panelOpacity: bezelFusedCorner ? ShellState.bezelFinish.opacity : Number(ShellState.barValue("top", "opacity") ?? 0.92)
        readonly property real borderSize: line.on ? line.width : 0
        readonly property bool prismRimOn: line.on && ShellState.barValue("top", "prismRim") === true && !ShellState.bezelMerged
        readonly property color accentInk: Theme.namedColor(bezelFusedCorner ? ShellState.bezelFinish.accent : ShellState.barValue("top", "accent"), Theme.decor)
        readonly property color fillColor: fillMode === "glass"
            ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(Math.min(panelOpacity, 0.78), Theme.glassFloor))
            : fillMode === "tinted"
            ? Qt.rgba(Theme.base.r * 0.86 + accentInk.r * 0.14, Theme.base.g * 0.86 + accentInk.g * 0.14, Theme.base.b * 0.86 + accentInk.b * 0.14, panelOpacity)
            : Theme.fill(fillMode, panelOpacity)
        // while music moves the frame past the corner, its outline steps back: one frame, one line
        readonly property bool swollen: bezelFusedCorner && Ui.frameSwell[scope.screen ? scope.screen.name : ""] === true
        readonly property color lineColor: swollen ? Qt.rgba(line.color.r, line.color.g, line.color.b, line.color.a * 0.3) : line.color

        visible: ShellState.barGeometryReady && keys.length > 0
        screen: scope.screen
        anchors {
            top: !isBottom; bottom: isBottom
            left: !isRight; right: isRight
        }
        // the window reaches the screen's edges, and on the other two sides it has room for the pod's shadow
        readonly property real room: Ui.editMode || bezelFusedCorner ? 0 : Shadows.room
        readonly property real plateX: isRight ? room : marginX; readonly property real plateY: isBottom ? room : marginY
        implicitWidth: podW + marginX + room
        implicitHeight: podH + marginY + room
        readonly property real podW: plan.w
        readonly property real podH: plan.h
        readonly property real stepRoom: 0          // hostInfo asks: a corner piece has no level edge a step could come out of
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-corner-" + cornerId
        WlrLayershell.layer: WlrLayer.Top

        function syncCornerReport() {
            const k = (scope.screen ? scope.screen.name : "") + ":" + cornerId
            if (visible && keys.length > 0 && !bezelFusedCorner) Ui.reportCornerSize(k, podW + marginX, podH + marginY)
            else Ui.reportCornerSize(k, 0, 0)
        }
        onVisibleChanged: Qt.callLater(syncCornerReport)
        onWidthChanged: Qt.callLater(syncCornerReport)
        onHeightChanged: Qt.callLater(syncCornerReport)
        Component.onCompleted: Qt.callLater(syncCornerReport)
        Component.onDestruction: Ui.reportCornerSize((scope.screen ? scope.screen.name : "") + ":" + cornerId, 0, 0)

        mask: Ui.editMode ? null : plateMask
        CornerMask { id: plateMask; pod: plate.owner }
        PanelShadows { part: "bar" }
        Item {
        id: plate
        readonly property var owner: pod
        CornerCaster { pod: pod }
        x: pod.plateX; y: pod.plateY
        width: pod.podW; height: pod.podH
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: pod.fillMode === "gradient" ? "transparent" : pod.fillColor
                fillGradient: pod.fillMode === "gradient" ? cGrad : null
                strokeColor: "transparent"; strokeWidth: -1
                PathSvg { path: pod.pathMain }
            }
            ShapePath {
                strokeColor: "transparent"; strokeWidth: -1
                fillColor: "transparent"
                fillGradient: pod.fillMode === "glass" ? cSheen : null
                PathSvg { path: pod.fillMode === "glass" ? pod.pathMain : "" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: pod.line.halo
                strokeWidth: pod.line.on ? pod.borderSize + 3 : -1
                PathSvg { path: pod.borderMode === "glow" ? pod.pathEdge : "" }
            }
            // the line runs along the free edge only, and out into the edge of the screen or the frame
            ShapePath {
                fillColor: "transparent"
                strokeColor: pod.line.on ? pod.lineColor : "transparent"
                strokeWidth: pod.line.on ? pod.borderSize : -1
                strokeStyle: pod.line.dashed ? ShapePath.DashLine : ShapePath.SolidLine
                joinStyle: ShapePath.MiterJoin
                PathSvg { path: pod.pathEdge }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: pod.line.doubleBevel ? Qt.rgba(pod.lineColor.r, pod.lineColor.g, pod.lineColor.b, 0.65) : "transparent"
                strokeWidth: 1
                PathSvg { path: pod.line.doubleBevel && pod.shown ? Shapes.paths(pod.plan, pod.cornerId, 0, pod.borderSize + 2.5).edge : "" }
            }
        }
        LinearGradient {
            id: cGrad
            x1: 0; y1: 0; x2: 0; y2: pod.podH
            GradientStop { position: 0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, pod.panelOpacity) }
            GradientStop { position: 1; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, pod.panelOpacity) }
        }
        LinearGradient {
            id: cSheen
            x1: 0; y1: 0; x2: 0; y2: Math.min(pod.podH, 44)
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.14) }
            GradientStop { position: 0.10; color: Theme.glassSheenTop }
            GradientStop { position: 0.52; color: Theme.glassSheenMid }
            GradientStop { position: 1; color: Theme.glassSheenEdge }
        }
        Loader {
            anchors.fill: parent
            active: pod.prismRimOn && pod.podW > 0 && pod.podH > 0 && pod.shown
            sourceComponent: PrismRim {
                id: cRim
                windowOrigin: Qt.point(pod.screenOriginX, pod.screenOriginY)
                path: pod.pathEdge
            }
        }

        CornerPieces { id: pieces; anchors.fill: parent; barWin: pod; cornerId: pod.cornerId; keys: pod.keys; kind: pod.kind; gap: Math.max(8, pod.rawInset) }

        // Edit-mode corner shape / arc selector pill
        Rectangle {
            id: cornerStyleBtn
            objectName: "cornerStyleBtn"
            z: 5
            readonly property bool selCorner: Ui.selectedCorner !== null && Ui.selectedCorner.cornerId === pod.cornerId
            function activate() {
                Ui.selected = null; Ui.selectedNotch = null
                Ui.selectedCorner = cornerStyleBtn.selCorner ? null : {
                    cornerId: pod.cornerId, screen: scope.screen,
                    x: pod.screenOriginX, y: pod.screenOriginY, w: pod.podW, h: pod.podH
                }
            }
            Accessible.role: Accessible.Button
            Accessible.name: "Configure corner " + pod.cornerId.toUpperCase()
            Accessible.onPressAction: cornerStyleBtn.activate()
            visible: Ui.editMode && pod.keys.length > 0
            // deep in the corner, clear of the modules
            x: pod.isRight ? pod.podW - width - 2 : 2
            y: pod.isBottom ? pod.podH - height - 2 : 2
            width: 20; height: 20; radius: 10   // big enough to find: it is the only way into a corner's toolbar
            color: selCorner ? Theme.signal : cBtnMa.containsMouse ? Theme.elevated : Theme.surface
            border.width: 1; border.color: selCorner ? Theme.signal : Theme.hairline
            Text {
                anchors.centerIn: parent; text: "◈"
                color: cornerStyleBtn.selCorner ? Theme.base : Theme.signal
                font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
            }
            MouseArea {
                id: cBtnMa
                anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: cornerStyleBtn.activate()
            }
        }

        PointerInkLayer { anchors.fill: parent; z: 55; barMode: true; active: pod.visible }   // pointer ink wake (layout.pointerInk)
        }
    }

    CornerPod { id: tl; cornerId: "tl" }
    CornerPod { id: tr; cornerId: "tr" }
    CornerPod { id: bl; cornerId: "bl" }
    CornerPod { id: br; cornerId: "br" }
    CornerRoom { output: scope.screen; pods: [tl, tr, bl, br] }
}
