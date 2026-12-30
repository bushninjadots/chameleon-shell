pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "./bar/BarGeometry.js" as BarGeometry
import "./bar/ModuleCatalog.js" as Catalog
import "../components/CornerGeometry.js" as CornerGeometry
import "../components/StepShape.js" as StepShape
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
        readonly property string edge: isBottom ? "bottom" : "top"
        readonly property bool vertical: false
        readonly property bool isCorner: true
        readonly property bool compactPressure: true
        readonly property string density: ShellState.barValue("top", "density") || "compact"
        readonly property string shape: ShellState.barValue("top", "shape") || "islands"
        readonly property string attach: ShellState.bar(cornerId.indexOf("b") >= 0 ? "bottom" : "top").attach || "floating"
        readonly property real barH: 32
        readonly property real barW: hubBox.implicitWidth + 8      // the upright arm's modules are as wide as the one in the corner (Module.railW)
        readonly property real rawInset: Math.max(0, BarGeometry.numberOr(ShellState.bar("top").gapsOut, 6))
        // consumed by Module.hostInfo(); the pod hugs its corner, so only the popup anchor matters
        readonly property real inset: 0
        readonly property var keys: (ShellState.layout.corners || {})[cornerId] || []
        readonly property bool lMode: keys.length >= 3

        readonly property var cornerStyle: (ShellState.layout.cornerStyles || {})[cornerId] || ({})
        readonly property bool bezelOn: ShellState.bezelWidth > 0
        readonly property string vBarId: isBottom ? "bottom" : "top"
        readonly property string barId: vBarId
        readonly property bool bezelFusedCorner: bezelOn && ShellState.frameModeOf(vBarId) === "fused"
        readonly property bool bezelMerged: bezelFusedCorner
        readonly property bool topFlush: bezelFusedCorner || ShellState.bar(vBarId).attach === "flush" || ShellState.bar(vBarId).shape === "full"
        readonly property real marginX: bezelOn ? (isRight ? ShellState.bezelRight : ShellState.bezelLeft) : (topFlush ? 0 : rawInset)
        readonly property real marginY: bezelFusedCorner
            ? (isBottom ? ShellState.bezelRimBottom : ShellState.bezelRimTop)
            : bezelOn ? ((isBottom ? ShellState.bezelRimBottom : ShellState.bezelRimTop) + rawInset)
            : (topFlush ? 0 : rawInset)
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

        readonly property var topBarCfg: ShellState.bar("top")
        readonly property bool concaveBar: (topBarCfg.notches || []).some(n => n && n.curve === "concave")
        readonly property var morphSpec: CornerGeometry.cornerMorphSpec(cornerId, keys.length, {
            radius: Number(ShellState.barValue("top", "cornerRadius")) || 0,
            chamfer: Number(ShellState.barValue("top", "chamferSize")) || 0,
            chamferAngle: Number(ShellState.barValue("top", "chamferAngle")) || 45,
            flush: topFlush,
            concave: concaveBar,
            cornerStyle: cornerStyle,
            bezelChamfer: ShellState.bezelWidth > 0 ? ShellState.bezelInnerChamfer : 0,
            bezelRadius: ShellState.bezelWidth > 0 ? ShellState.bezelInnerRadius : 0
        })
        // a quarter circle as tall as the pod, not an ellipse as long as its modules
        readonly property var podShape: arcMode && cornerStyle.radius === undefined ? Object.assign({}, morphSpec, { innerRadius: podH }) : morphSpec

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

        readonly property real armH: Math.max(36, Math.max(hRow.implicitHeight, hubBox.implicitHeight) + 14)
        readonly property real armW: Math.max(44, Math.max(vCol.implicitWidth, hubBox.implicitWidth) + 16)
        readonly property real padCut: (morphSpec.mode === "chamfer" || morphSpec.mode === "cut") ? 14 : 12
        readonly property bool arcMode: !lMode && morphSpec.mode === "semicircle"

        visible: ShellState.barGeometryReady && keys.length > 0
        screen: scope.screen
        anchors {
            top: !isBottom; bottom: isBottom
            left: !isRight; right: isRight
        }
        readonly property real editRoom: Ui.editMode && !lMode ? 18 : 0          // the ◈ button sits beside the modules, not over them
        // the window reaches the screen's edges, and on the other two sides it has room for the pod's shadow
        readonly property real room: Ui.editMode || bezelFusedCorner ? 0 : Shadows.room
        readonly property real plateX: isRight ? room : marginX; readonly property real plateY: isBottom ? room : marginY
        implicitWidth: podW + marginX + room
        implicitHeight: stepRoom + podH + marginY + room
        readonly property real podW: editRoom + Math.ceil(lMode ? (armW + hRow.implicitWidth + 18) : (arcMode ? singleBox.implicitWidth + 28 : (singleBox.implicitWidth + padCut * 2)))
        // the stepped border, on the pod or on the level arm of an L; an arc has no level edge to put it in
        readonly property bool stepped: borderMode === "stepped" && (line.on || ShellState.barLineless) && !arcMode
        readonly property string stepShow: ShellState.barValue(vBarId, "stepShow") || "line"
        readonly property string stepShape: ShellState.barValue(vBarId, "stepShape") || "original"
        readonly property real stepRoom: stepped ? StepShape.room(stepShape, stepShow, false) : 0
        readonly property StepHost stepper: stepLoader.item as StepHost
        // cornerPath draws every pod as the top left one, so a pod on the right hands its steps over mirrored
        readonly property var stepSides: {
            if (!stepped || !stepper || !stepper.plan) return null
            const put = l => l.map(s => { const c = s.c + stepLoader.x; return Object.assign({}, s, { c: isRight ? podW - c : c }) })
            return StepShape.sides({ back: put(stepper.plan.back), lead: put(stepper.plan.lead) })
        }
        readonly property real podH: Math.ceil(lMode ? (armH + vCol.implicitHeight + 16) : (arcMode ? singleBox.implicitHeight + 22 : (singleBox.implicitHeight + 16)))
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

        readonly property string pathMain: CornerGeometry.cornerPath(podW, podH, Object.assign({
            inset: borderSize / 2,
            armX: armW,
            armY: armH, steps: stepSides
        }, podShape))

        mask: Ui.editMode ? null : plateMask
        Region { id: plateMask; item: plate }
        // the pod itself; the rest of its window is room for a step that comes out
        PanelShadows { part: "bar" }
        Item {
        id: plate
        CornerCaster { pod: pod }
        x: pod.plateX; y: pod.plateY + (pod.isBottom ? pod.stepRoom : 0)
        width: pod.podW; height: pod.podH
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "transparent"
                strokeColor: pod.line.halo
                strokeWidth: pod.line.on ? pod.borderSize + 3 : -1
                PathSvg { path: pod.keys.length > 0 && pod.borderMode === "glow" ? pod.pathMain : "" }
            }
            ShapePath {
                fillColor: pod.fillMode === "gradient" ? "transparent" : pod.fillColor
                fillGradient: pod.fillMode === "gradient" ? cGrad : null
                strokeColor: pod.line.on ? pod.lineColor : "transparent"
                strokeWidth: pod.line.on ? pod.borderSize : -1
                strokeStyle: pod.line.dashed ? ShapePath.DashLine : ShapePath.SolidLine
                joinStyle: ShapePath.MiterJoin
                PathSvg { path: pod.keys.length > 0 ? pod.pathMain : "" }
            }
            ShapePath {
                strokeColor: "transparent"
                fillColor: "transparent"
                fillGradient: pod.fillMode === "glass" ? cSheen : null
                PathSvg {
                    path: pod.fillMode === "glass" && pod.keys.length > 0 ? CornerGeometry.cornerPath(pod.podW, pod.podH, Object.assign({
                        inset: pod.borderSize + 0.5, armX: pod.armW, armY: pod.armH, steps: pod.stepSides
                    }, pod.podShape)) : ""
                }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: pod.line.doubleBevel ? Qt.rgba(pod.lineColor.r, pod.lineColor.g, pod.lineColor.b, 0.65) : "transparent"
                strokeWidth: 1
                PathSvg {
                    path: pod.line.doubleBevel ? CornerGeometry.cornerPath(pod.podW, pod.podH, Object.assign({
                        inset: pod.borderSize + 2.5, armX: pod.armW, armY: pod.armH, steps: pod.stepSides
                    }, pod.podShape)) : ""
                }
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
            active: pod.prismRimOn && pod.podW > 0 && pod.podH > 0 && pod.keys.length > 0
            sourceComponent: PrismRim {
                id: cRim
                windowOrigin: Qt.point(pod.screenOriginX, pod.screenOriginY)
                path: CornerGeometry.cornerPath(pod.podW, pod.podH, Object.assign({
                    inset: cRim.rimWidth / 2, armX: pod.armW, armY: pod.armH, steps: pod.stepSides
                }, pod.podShape))
            }
        }

        Loader {
            id: stepLoader
            z: 1.5
            x: pod.lMode && !pod.isRight ? pod.armW : 0
            y: pod.lMode && pod.isBottom ? pod.podH - pod.armH : 0
            width: pod.lMode ? pod.podW - pod.armW : pod.podW; height: pod.lMode ? pod.armH : pod.podH
            active: pod.stepped && pod.keys.length > 0
            sourceComponent: StepHost {
                edge: pod.edge; shape: pod.stepShape; show: pod.stepShow
                margin: 16; barKey: pod.cornerId; rank: 4 + ["tl", "tr", "bl", "br"].indexOf(pod.cornerId); screen: pod.screen; quiet: pod.bentoView !== ""; lineColor: pod.line.color
            }
        }

        // 1-2 module compact corner gusset layout (zero empty vertical stubs)
        Row {
            id: singleBox
            visible: !pod.lMode && pod.keys.length > 0
            spacing: 6
            // in an arc the modules sit in the screen corner, so the curve passes outside their plates
            x: pod.arcMode ? (pod.isRight ? pod.podW - width - 9 : 9)
                           : (pod.isRight ? Math.round((pod.podW + pod.editRoom - width) / 2 + 2) : Math.round((pod.podW - pod.editRoom - width) / 2 - 2))
            y: pod.arcMode ? (pod.isBottom ? pod.podH - height - 8 : 8)
                           : (pod.isBottom ? Math.round((pod.podH - height) / 2 + 2) : Math.round((pod.podH - height) / 2 - 2))
            Repeater {
                model: !pod.lMode ? pod.keys : []
                BarModuleSlot { required property string modelData; barWin: pod; key: modelData; section: pod.cornerId; anchors.verticalCenter: parent ? parent.verticalCenter : undefined }
            }
        }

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
            // in an L, just inside the elbow
            x: pod.lMode ? (pod.isRight ? pod.podW - pod.armW - width - 3 : pod.armW + 3) : pod.isRight ? 3 : Math.max(2, pod.podW - width - 3)
            y: pod.lMode ? (pod.isBottom ? pod.podH - pod.armH - height - 3 : pod.armH + 3) : pod.isBottom ? 3 : Math.max(2, pod.podH - height - 3)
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

        // Multi-module L-elbow layout: first module at vertex, odd along horizontal arm, even along vertical arm
        Item {
            id: hubBox
            visible: pod.lMode
            x: pod.isRight ? (pod.podW - pod.armW + Math.round((pod.armW - width) / 2)) : Math.round((pod.armW - width) / 2)
            y: pod.isBottom ? (pod.podH - pod.armH + Math.round((pod.armH - height) / 2)) : Math.round((pod.armH - height) / 2)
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
            y: pod.isBottom ? (pod.podH - Math.round((pod.armH + height) / 2)) : Math.round((pod.armH - height) / 2)
            Repeater {
                model: pod.lMode ? pod.keys.filter((_, i) => i > 0 && i % 2 === 1) : []
                BarModuleSlot { required property string modelData; barWin: pod; key: modelData; section: pod.cornerId; anchors.verticalCenter: parent ? parent.verticalCenter : undefined }
            }
        }
        Column {
            id: vCol
            visible: pod.lMode
            spacing: 6
            x: pod.isRight ? (pod.podW - Math.round((pod.armW + width) / 2)) : Math.round((pod.armW - width) / 2)
            y: pod.isBottom ? 6 : (pod.armH + 6)
            Repeater {
                model: pod.lMode ? pod.keys.filter((_, i) => i > 0 && i % 2 === 0) : []
                BarModuleSlot { required property string modelData; barWin: pod; key: modelData; section: pod.cornerId; forceVertical: true; anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined }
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
