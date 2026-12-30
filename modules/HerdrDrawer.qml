pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.herdr
import "herdr/HerdrGeom.js" as Geom

// HerdrDrawer — grows out of whatever the bar is (Figma 08_Herdr_Monitor §02–04): one outline fused with the host
// (notch tab, island, pill, dock, bezel, ruler); frameless bars get a chamfered panel tied by a 2×12 connector.
// Layouts (one PopupWindow): flyout 340 (+ DetailCard sliding out beside it on hover, placed right or left so it
// never leaves the screen) · split 590 (list + embedded card) · compact 310 (list only) · trace (opens on TRACE).
// The TRACE tab always widens the panel to 610. Open / close / pin state lives in HerdrModule.
PopupWindow {
    id: pop

    required property var module
    readonly property var bar: module.bar
    readonly property var host: module.hostInfo() || ({ kind: "island", x1: 0, x2: 420, T: 36, mid: 210, bottom: false, winW: 420, inset: 0, radius: 8, chamfer: 0, bezelChamfer: 17 })
    readonly property string kind: host.kind
    readonly property bool flip: host.bottom
    readonly property bool detached: Boolean(bar.popouts?.detached)
    readonly property bool frameless: detached || kind === "frameless"
    readonly property string layoutName: module.drawerLayout
    property int tab: 0
    readonly property string zoom: HerdrService.traceZoom
    property string traceSpace: ""

    // primary panel
    readonly property real dw: tab === 1 ? 610 : tab === 2 ? 420 : layoutName === "split" ? 590 : layoutName === "compact" ? 380 : 340
    readonly property real viewNat: tab === 1 ? traceView.naturalHeight : tab === 2 ? queueView.naturalHeight : wsView.naturalHeight
    readonly property real dd: Math.round(Math.min(tab === 0 && layoutName === "compact" ? 210 : 460, Math.max(layoutName === "compact" ? 150 : 190, viewNat + 42 + header.implicitHeight)))
    readonly property var st: Geom.style(kind, host.radius || 8, host.chamfer, host.bezelChamfer)
    readonly property real edgeMin: (kind === "ruler" || kind === "bezel" || host.x1 <= 0) ? 0 : host.inset
    readonly property real dx1: {   // centred on the module, kept on screen, snapped flush to a near host edge
        let a = Math.max(edgeMin, Math.min(host.mid - dw / 2, host.winW - edgeMin - dw))
        if (!frameless && Math.abs(a - host.x1) < 24) a = host.x1
        else if (!frameless && Math.abs(a + dw - host.x2) < 24) a = host.x2 - dw
        return Math.round(a)
    }
    readonly property real gapY: detached ? 4 : frameless ? 8 : 0
    readonly property real swellSide: frameless || showSide ? 0 : Math.max(0, Math.min(Ui.swellRoom, dx1 - st.s - line.bleed, host.winW - dx1 - dw - st.s - line.bleed)); readonly property real margin: st.s + line.bleed + swellSide
    readonly property real topPad: st.s + st.hr + 3
    readonly property real x0: dx1 - margin; readonly property var swell: frameless ? null : Ui.panelSwell(bar, (bar.screenOriginX || 0) + x0, swellSide, Ui.swellRoom, 1)
    readonly property real strokeHalf: line.on ? line.width / 2 : 0
    readonly property real ph: topPad + gapY + dd + line.bleed + (frameless ? 0 : Ui.swellRoom)   // room for the glow and the swell past the far edge
    readonly property var outline: frameless ? null
        : Geom.paths({ hx1: host.x1 + (kind === "island" ? strokeHalf : 0) - x0, hx2: host.x2 - (kind === "island" ? strokeHalf : 0) - x0,
                       dx1: margin, dx2: margin + dw, T: topPad - strokeHalf, d: dd + strokeHalf,
                       s: st.s, sh: st.sh, hr: st.hr, br: st.br, bst: st.bst })

    // side DetailCard (flyout / trace layouts): right of the panel when it fits, else left
    readonly property real sideW: 310
    readonly property real sideGap: 8
    readonly property var sideWorkspace: {
        if (layoutName !== "flyout" && layoutName !== "trace") return null
        if (tab === 0) return wsView.activeWorkspace
        if (traceSpace === "") return null
        for (const w of (HerdrService.allWorkspaces || HerdrService.workspaces || []))
            if (String(w.id) === traceSpace || String(w.rawSpaceId) === traceSpace) return w
        return null
    }
    readonly property bool fitsRight: dx1 + dw + sideGap + sideW <= host.winW - 8
    readonly property bool fitsLeft: dx1 - sideGap - sideW >= 8
    readonly property bool showSide: sideWorkspace !== null && (fitsRight || fitsLeft)
    readonly property bool sideLeft: showSide && !fitsRight
    readonly property real ox: sideLeft ? sideW + sideGap : 0
    readonly property real sideH: Math.min(460, Math.max(120, sideCard.implicitHeight))
    readonly property real totalH: showSide ? Math.max(ph, topPad + gapY + sideH + 2) : ph
    readonly property real oy: flip ? totalH - ph : 0
    readonly property real sideX: sideLeft ? margin : ox + margin + dw + sideGap
    readonly property real sideY: flip ? totalH - topPad - gapY - sideH : topPad + gapY
    readonly property real sideR: st.bst === "round" ? Math.min(st.br, 12) : 0
    readonly property real sideC: st.bst === "chamfer" ? Math.min(st.br, 8) : 0
    readonly property var fillSpec: { const s = Theme.barPopoutFill(bar, host.T, module); return detached && !s.custom ? bar.popouts.withAlpha(s, 0.94) : s }
    readonly property var line: Theme.barPopoutStroke(bar, module)
    readonly property color fillColor: fillSpec.start
    // dividers from the ink, not the surface ramp: crisp on light and dark schemes over any wallpaper
    readonly property color edge: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
    // glass / frameless fills can sit thin over a bright wallpaper: deepen the smoke behind the content only
    readonly property real scrimDepth: Math.max(0, Math.min(0.4, Math.max(0.8, Theme.glassFloor) - fillColor.a))
    function close() { module.pinned = false; module.isOpen = false }
    readonly property real room: Shadows.room; readonly property real roomTop: flip ? room : 0      // free window for the shadow, none towards the bar
    readonly property real boxW: ox + margin + dw + (showSide && !sideLeft ? sideGap + sideW + 1 : margin)
    implicitWidth: boxW + 2 * room; implicitHeight: totalH + room; mask: Region { item: body }
    color: "transparent"
    visible: true
    anchor.window: bar
    anchor.rect.x: Math.round(x0 - ox) - room
    anchor.rect.y: Math.round(flip ? host.T - totalH + topPad : host.T - topPad) - roomTop
    onTabChanged: traceSpace = ""
    Component.onCompleted: tab = module.requestedTab >= 0 ? module.requestedTab : layoutName === "trace" ? 1 : HerdrService.lastTab
    Connections { target: pop.module; function onTabRequested(index) { pop.tab = index } } FrameLinkReporter { bar: pop.bar; part: "popup"; value: !pop.frameless && pop.bar.bezelMerged ? { x0: pop.dx1 - pop.st.s, x1: pop.dx1 + pop.dw + pop.st.s, reach: pop.dd, amount: 1 } : null }
    Connections {
        target: HerdrService
        function onJumpSucceeded() { if (pop.module.isOpen) { HerdrService.markSeen(); pop.close() } }
    }
    HyprlandFocusGrab {
        windows: [pop, pop.bar]
        active: pop.module.pinned
        onCleared: pop.close()
    }

    PanelShadows { part: "popups"; nearTop: pop.flip || pop.frameless ? 0 : pop.topPad }
    Item {
        id: body
        x: pop.room; y: pop.roomTop; width: pop.boxW; height: pop.totalH
        Loader {
            x: pop.ox + pop.margin + 4; width: pop.dw - 8
            y: pop.oy + (pop.flip ? pop.ph - pop.topPad - pop.gapY - pop.dd + 4 : pop.topPad + pop.gapY + 2)
            height: pop.dd - 6; z: 1; clip: true
            Component.onCompleted: setSource(Qt.resolvedUrl("bento/BentoInkBackdrop.qml"), { shown: false })
            onLoaded: {
                item.shown = Qt.binding(() => pop.visible && pop.module.isOpen)
                item.showAmbientOrb = false; item.silkOpacity = 0.14
                item.edgeMarks = Qt.binding(() => !pop.detached)
                item.cornerRadius = pop.st.bst === "round" ? Math.min(pop.st.br, 10) : 2
                item.useExternalPointer = true
                item.extMousePos = Qt.binding(() => Qt.vector2d(herdrPtr.pointerPos.x - x, herdrPtr.pointerPos.y - y))
                item.extMouseStrength = Qt.binding(() => herdrPtr.pointerStrength)
            }
        }
        PointerInkLayer { id: herdrPtr; anchors.fill: parent; z: 55; active: pop.visible && pop.module.isOpen }

        Item {   // primary outline, fused with the host
            x: pop.ox; y: pop.oy
            width: pop.dw + pop.margin * 2; height: pop.ph
            PopoutOutline {   // shared popout finish; the frameless panel's paths follow as extra children
                anchors.fill: parent
                transform: Scale { yScale: pop.flip ? -1 : 1; origin.y: pop.ph / 2 }
                line: pop.line; fillSpec: pop.fillSpec; solidFill: pop.fillColor; swell: pop.swell
                fillPath: pop.frameless ? "" : pop.outline.fill
                strokePath: pop.frameless ? "" : pop.outline.stroke
                innerX1: pop.frameless ? NaN : pop.margin; innerX2: pop.margin + pop.dw
                innerNear: pop.topPad - pop.strokeHalf; innerFar: pop.topPad + pop.dd
                innerCorner: pop.st.bst === "square" ? 0 : pop.st.br; innerChamfer: pop.st.bst !== "round"
                gradTop: pop.topPad - pop.strokeHalf; gradBottom: pop.topPad + pop.dd
                LinearGradient { id: herdrGrad; x1: 0; y1: pop.topPad; x2: 0; y2: pop.topPad + pop.dd; GradientStop { position: 0; color: pop.fillSpec.start } GradientStop { position: 1; color: pop.fillSpec.end } }
                ShapePath { fillColor: "transparent"; strokeColor: pop.line.halo; strokeWidth: pop.frameless && pop.line.on ? pop.line.width + 3 : -1; PathSvg { path: pop.frameless ? Geom.panel(pop.margin, pop.topPad + pop.gapY, pop.dw, pop.dd, 6) : "" } }
                ShapePath {   // frameless: a standalone chamfered panel below a short connector
                    fillColor: pop.fillSpec.gradient ? "transparent" : pop.fillColor
                    fillGradient: pop.fillSpec.gradient ? herdrGrad : null
                    strokeColor: pop.line.color
                    strokeWidth: pop.frameless && pop.line.on ? pop.line.width : -1
                    strokeStyle: pop.line.dashed ? ShapePath.DashLine : ShapePath.SolidLine
                    PathSvg { path: pop.frameless ? Geom.panel(pop.margin, pop.topPad + pop.gapY, pop.dw, pop.dd, 6) : "" }
                }
            }
            PrismRim {   // the prism edge light every other popout continues on a prism bar
                readonly property bool rimOn: Boolean(!pop.frameless && pop.bar && pop.bar.prismRimOn && pop.line.on)
                visible: rimOn; active: rimOn
                anchors.fill: parent
                transform: Scale { yScale: pop.flip ? -1 : 1; origin.y: pop.ph / 2 }
                path: rimOn ? pop.outline.stroke : ""; swell: pop.swell; swellBox: Qt.rect(pop.margin, pop.topPad - pop.strokeHalf, pop.dw, pop.dd + pop.strokeHalf)
                rimWidth: Math.max(1.25, pop.line.width)
                windowOrigin: Qt.point((pop.bar.windowOrigin !== undefined ? pop.bar.windowOrigin.x : 0) + pop.anchor.rect.x + pop.room + pop.ox,
                                       (pop.bar.windowOrigin !== undefined ? pop.bar.windowOrigin.y : 0) + pop.anchor.rect.y + pop.roomTop + pop.oy)
            }
            Rectangle {
                visible: pop.frameless && !pop.detached
                x: Math.round(pop.host.mid - pop.x0 - 1); width: 2; height: 12
                y: pop.flip ? pop.ph - pop.topPad - 12 + 4 : pop.topPad - 4
                color: Theme.decor   // structural connector (signal is focus only; matches Bento's)
            }
        }

        Rectangle {   // smoked-glass backing under the content (0 when the host fill is already dense enough)
            visible: pop.scrimDepth > 0.01
            x: pop.ox + pop.margin + 4; width: pop.dw - 8
            y: pop.oy + (pop.flip ? pop.ph - pop.topPad - pop.gapY - pop.dd + 4 : pop.topPad + pop.gapY + 2)
            height: pop.dd - 6
            radius: pop.st.bst === "round" ? Math.min(pop.st.br, 10) : 2
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, pop.scrimDepth)
        }
        Rectangle {
            x: pop.ox + pop.margin + 12; width: pop.dw - 24
            y: pop.oy + (pop.flip ? pop.ph - pop.topPad - pop.gapY - pop.dd + 5 : pop.topPad + pop.gapY + 3)
            height: 1; visible: !ShellState.lineless; color: Theme.glassSheenTop; z: 2
        }

        Item {
            x: pop.ox + pop.margin; y: pop.oy + (pop.flip ? pop.ph - pop.topPad - pop.gapY - pop.dd : pop.topPad + pop.gapY); width: pop.dw; height: pop.dd
            ShadowCaster { radius: pop.st.bst === "round" ? pop.st.br : 0; chamfer: pop.st.bst === "chamfer" ? pop.st.br : 0 }
        }
        GridLayout {
            columns: 1; rowSpacing: 0
            x: pop.ox + pop.margin + 10
            width: pop.dw - 20
            y: pop.oy + (pop.flip ? pop.ph - pop.topPad - pop.gapY - pop.dd + 8 : pop.topPad + pop.gapY + 6)
            height: pop.dd - 14

            HerdrHeader {
                id: header
                Layout.row: pop.flip ? 4 : 0
                Layout.fillWidth: true
                Layout.preferredHeight: implicitHeight
                tab: pop.tab
                zoom: pop.zoom
                pinned: pop.module.pinned
                onTabPicked: index => { pop.tab = index; HerdrService.setLastTab(index); if (index !== 2) HerdrService.markSeen() }
                onZoomPicked: name => HerdrService.setTraceZoom(name)
                onPinToggled: pop.module.pinned = !pop.module.pinned
                onCloseRequested: pop.close()
            }
            Rectangle { Layout.row: 1; Layout.fillWidth: true; Layout.preferredHeight: 1; color: pop.edge }
            StackLayout {
                Layout.row: 2
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: pop.tab
                HerdrWorkspacesView {
                    id: wsView
                    layoutMode: pop.layoutName === "split" ? "split" : pop.layoutName === "compact" ? "compact" : "flyout"
                }
                HerdrTraceView {
                    id: traceView
                    zoom: pop.zoom
                    onLaneHovered: spaceID => pop.traceSpace = spaceID
                }
                HerdrQueueView { id: queueView }
            }
            Rectangle { Layout.row: 3; Layout.fillWidth: true; Layout.preferredHeight: 1; color: pop.edge }
            RowLayout {   // footer: idle toggle · layout chips
                Layout.row: pop.flip ? 0 : 4
                Layout.fillWidth: true
                Layout.preferredHeight: 24
                spacing: 4
                HerdrLabel {
                    visible: pop.tab === 0 && ((HerdrService.idleSpacesCount || 0) > 0 || HerdrService.showIdle)
                    text: HerdrService.showIdle ? qsTr("Hide idle") : qsTr("Show %1 idle").arg(HerdrService.idleSpacesCount || 0)
                    size: "xs"
                    color: idleHover.hovered ? Theme.text : Theme.textSecondary
                    HoverHandler { id: idleHover; cursorShape: Qt.PointingHandCursor }
                    PanelAction { anchors.fill: parent; label: parent.text; onActivated: HerdrService.toggleShowIdle() }
                }
                HerdrLabel {
                    visible: pop.tab === 2
                    text: qsTr("Enter goes to it · X marks it as seen")
                    size: "sm"
                    color: Theme.textSecondary
                }
                Item { Layout.fillWidth: true }
                HerdrLabel {
                    visible: HerdrService.jumpError !== ""
                    text: "[!] " + HerdrService.jumpError   // warning always carries [!]
                    size: "xs"
                    color: Theme.warning
                }
                Repeater {
                    model: pop.tab === 2 ? [] : ["flyout", "split", "compact"]
                    delegate: Rectangle {
                        id: chip
                        required property string modelData
                        readonly property bool on: pop.layoutName === modelData
                        Layout.preferredHeight: 16
                        Layout.preferredWidth: chipLabel.implicitWidth + 10
                        radius: Theme.corner(5)
                        color: on ? Theme.signal : chipHover.hovered ? Theme.elevated : "transparent"
                        border { width: 1; color: on ? Theme.signal : Theme.outlineOf(Theme.text, 0.16) }
                        HerdrLabel { id: chipLabel; anchors.centerIn: parent; text: chip.modelData.charAt(0).toUpperCase() + chip.modelData.slice(1); size: "xs"; color: chip.on ? Theme.base : Theme.textSecondary }
                        HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                        PanelAction { anchors.fill: parent; label: chip.modelData; onActivated: ShellState.setModule(pop.module.moduleKey, "herdrDrawerLayout", chip.modelData) }
                    }
                }
            }
        }

        Item {   // side DetailCard, its own frame in the host's corner language
            id: sideBox
            visible: pop.showSide
            x: pop.sideX; y: pop.sideY
            width: pop.sideW; height: pop.sideH
            onVisibleChanged: if (visible) fadeIn.restart()
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                LinearGradient { id: sideGrad; x1: 0; y1: 0; x2: 0; y2: pop.sideH; GradientStop { position: 0; color: pop.fillSpec.start } GradientStop { position: 1; color: pop.fillSpec.end } }
                ShapePath { fillColor: pop.fillSpec.gradient ? "transparent" : pop.fillColor; fillGradient: pop.fillSpec.gradient ? sideGrad : null; strokeColor: "transparent"; PathSvg { path: pop.sideC > 0 ? Geom.panel(0.5, 0.5, pop.sideW - 1, pop.sideH - 1, pop.sideC) : "" } }
                ShapePath { fillColor: "transparent"; strokeColor: pop.line.halo; strokeWidth: pop.line.on ? pop.line.width + 3 : -1; PathSvg { path: pop.sideC > 0 ? Geom.panel(0.5, 0.5, pop.sideW - 1, pop.sideH - 1, pop.sideC) : "" } }
                ShapePath {
                    fillColor: "transparent"; strokeColor: pop.line.color; strokeWidth: pop.line.on ? pop.line.width : -1
                    strokeStyle: pop.line.dashed ? ShapePath.DashLine : ShapePath.SolidLine
                    PathSvg { path: pop.sideC > 0 ? Geom.panel(0.5, 0.5, pop.sideW - 1, pop.sideH - 1, pop.sideC) : "" }
                }
            }
            Rectangle {
                visible: pop.sideC === 0; anchors.fill: parent; radius: pop.sideR
                gradient: pop.fillSpec.gradient ? rectSideGrad : null
                color: pop.fillSpec.gradient ? "transparent" : pop.fillColor
                border { width: pop.line.on ? pop.line.width : 0; color: pop.line.color }
                Gradient { id: rectSideGrad; GradientStop { position: 0; color: pop.fillSpec.start } GradientStop { position: 1; color: pop.fillSpec.end } }
            }
            OpacityAnimator { id: fadeIn; target: sideBox; from: 0; to: 1; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
            ShadowCaster { on: pop.showSide; radius: pop.sideR; chamfer: pop.sideC }
            HerdrDetailCard {
                id: sideCard
                width: pop.sideW
                height: pop.sideH
                clip: true
                visible: pop.showSide
                workspace: pop.sideWorkspace
            }
        }

        HoverHandler { onHoveredChanged: pop.module.hoverDrawer = hovered }
        Accessible.role: Accessible.Pane
        Accessible.name: "Herdr agents drawer"
        TapHandler { onTapped: if (pop.module.isOpen && !pop.module.pinned) pop.module.pinned = true }
        focus: true
        Keys.onPressed: event => {
            if (pop.activeFocusItem && pop.activeFocusItem.cursorPosition !== undefined) return
            const k = event.key
            if (k === Qt.Key_Escape) pop.close()
            else if (k === Qt.Key_1) { pop.tab = 0; HerdrService.setLastTab(0); HerdrService.markSeen() }
            else if (k === Qt.Key_2) { pop.tab = 1; HerdrService.setLastTab(1); HerdrService.markSeen() }
            else if (k === Qt.Key_3) { pop.tab = 2; HerdrService.setLastTab(2) }
            else if (k === Qt.Key_I) HerdrService.toggleShowIdle()
            else if (pop.tab !== 0) return
            else if (k === Qt.Key_J || k === Qt.Key_Down) wsView.move(1)
            else if (k === Qt.Key_K || k === Qt.Key_Up) wsView.move(-1)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) wsView.activate()
            else return
            event.accepted = true
        }
    }

    // close: fade + slide back into the bar (Theme.surfaceCloseMs, ease-in), then HerdrModule unloads it
    property bool closing: false
    function playClose() { closing = true; openSlide.stop(); closeAnim.restart() }
    function cancelClose() { closeAnim.stop(); closing = false; body.opacity = 1; body.y = pop.roomTop }
    ParallelAnimation {
        id: closeAnim
        OpacityAnimator { target: body; to: 0; duration: Theme.surfaceCloseMs; easing.type: Easing.InCubic }
        YAnimator { target: body; to: pop.roomTop + (pop.flip ? 8 : -8); duration: Theme.surfaceCloseMs; easing.type: Easing.InCubic }
        onFinished: if (pop.closing && !pop.module.isOpen) pop.module.drawerUnload()
    }
    // open: shared surface timing (Theme.surfaceOpenMs) slide out of the bar (render thread); none with reduced motion
    YAnimator {
        id: openSlide
        target: body
        from: pop.roomTop + (pop.flip ? 8 : -8); to: pop.roomTop
        duration: Theme.surfaceOpenMs
        easing.type: Easing.OutCubic
        running: !Theme.reducedMotion
    }
    Component.onDestruction: module.hoverDrawer = false
}
