pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.modules.herdr
import "herdr/HerdrGeom.js" as Geom

// HerdrDrawer — grows out of whatever the bar is (Figma 08_Herdr_Monitor §02–04). One outline with the host:
// notch tab (45° slopes), island (its radius/chamfer), pill (10px fillets), dock (square), bezel (17px chamfer),
// bottom ruler (mirrored, rises). Frameless bars get a separate chamfered panel tied by a 2×12 signal connector.
// Hosted by HerdrModule; open/close/pin state lives there.
PopupWindow {
    id: pop

    required property var module
    readonly property var bar: module.bar
    readonly property var host: module.hostInfo() || ({ kind: "island", x1: 0, x2: 420, T: 36, mid: 210, bottom: false, winW: 420, inset: 0, radius: 8, chamfer: 0, bezelChamfer: 17 })
    readonly property string kind: host.kind
    readonly property bool flip: host.bottom
    readonly property bool frameless: kind === "frameless"
    readonly property string layoutName: module.drawerLayout
    readonly property real dw: 380
    readonly property real dd: layoutName === "compact" ? 150 : 210
    readonly property var st: Geom.style(kind, host.radius || 8, host.chamfer, host.bezelChamfer)

    // drawer span in bar-window coords: centred on the module, kept on screen, snapped flush to a near host edge
    readonly property real edgeMin: (kind === "ruler" || kind === "bezel" || host.x1 <= 0) ? 0 : host.inset
    readonly property real dx1: {
        let a = Math.max(edgeMin, Math.min(host.mid - dw / 2, host.winW - edgeMin - dw))
        if (!frameless && Math.abs(a - host.x1) < 24) a = host.x1
        else if (!frameless && Math.abs(a + dw - host.x2) < 24) a = host.x2 - dw
        return Math.round(a)
    }
    readonly property real gapY: frameless ? 8 : 0
    readonly property real margin: st.s + 2
    readonly property real topPad: st.s + st.hr + 3
    readonly property real x0: dx1 - margin
    readonly property real ph: topPad + gapY + dd + 2
    readonly property var outline: frameless ? null
        : Geom.paths({ hx1: host.x1 - x0, hx2: host.x2 - x0, dx1: margin, dx2: margin + dw, T: topPad, d: dd,
                       s: st.s, sh: st.sh, hr: st.hr, br: st.br, bst: st.bst })

    readonly property string fillMode: ShellState.barValue(bar.barId, "fill") || "solid"
    readonly property real panelOpacity: Number(ShellState.barValue(bar.barId, "opacity") ?? 0.92)
    readonly property bool hasBorder: (ShellState.barValue(bar.barId, "border") || "hairline") !== "none"
    readonly property color fillColor: fillMode === "glass" ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.min(panelOpacity, 0.55))
                                     : Theme.fill(fillMode === "none" || fillMode === "solid" || fillMode === "glass" ? fillMode : "solid",
                                                  fillMode === "none" ? 0.92 : panelOpacity)

    property int tab: layoutName === "trace" ? 1 : 0
    property string machine: "ALL"
    property string zoom: "1H"

    function close() { module.pinned = false; module.isOpen = false }

    implicitWidth: dw + margin * 2
    implicitHeight: ph
    color: "transparent"
    visible: true
    anchor.window: bar
    anchor.rect.x: Math.round(x0)
    anchor.rect.y: Math.round(flip ? host.T - ph + topPad : host.T - topPad)

    HyprlandFocusGrab {
        windows: [pop, pop.bar]
        active: pop.module.pinned
        onCleared: pop.close()
    }

    Item {
        id: body
        width: pop.implicitWidth
        height: pop.ph

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            transform: Scale { yScale: pop.flip ? -1 : 1; origin.y: pop.ph / 2 }
            ShapePath {
                fillColor: pop.fillColor
                strokeColor: "transparent"
                PathSvg { path: pop.frameless ? "" : pop.outline.fill }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: pop.hasBorder ? Theme.hairline : "transparent"
                strokeWidth: Number(ShellState.barValue(pop.bar.barId, "borderSize") ?? 1)
                PathSvg { path: pop.frameless ? "" : pop.outline.stroke }
            }
            ShapePath {   // frameless: a standalone chamfered panel below a short connector
                fillColor: pop.fillColor
                strokeColor: Theme.hairline
                strokeWidth: 1
                PathSvg { path: pop.frameless ? Geom.panel(pop.margin, pop.topPad + pop.gapY, pop.dw, pop.dd, 6) : "" }
            }
        }
        Rectangle {
            visible: pop.frameless
            x: Math.round(pop.host.mid - pop.x0 - 1); width: 2; height: 12
            y: pop.flip ? pop.ph - pop.topPad - 12 + 4 : pop.topPad - 4
            color: Theme.signal
        }

        GridLayout {
            id: content
            columns: 1
            rowSpacing: 4
            x: pop.margin + 10
            width: pop.dw - 20
            y: pop.flip ? pop.ph - pop.topPad - pop.gapY - pop.dd + 8 : pop.topPad + pop.gapY + 6
            height: pop.dd - 16

            HerdrHeader {
                Layout.row: pop.flip ? 2 : 0
                Layout.fillWidth: true
                Layout.preferredHeight: 24
                tab: pop.tab
                machine: pop.machine
                zoom: pop.zoom
                pinned: pop.module.pinned
                onTabPicked: index => pop.tab = index
                onMachinePicked: name => pop.machine = name
                onZoomPicked: name => pop.zoom = name
                onPinToggled: pop.module.pinned = !pop.module.pinned
                onCloseRequested: pop.close()
            }
            Rectangle { Layout.row: 1; Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }
            StackLayout {
                Layout.row: pop.flip ? 0 : 2
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: pop.tab
                HerdrWorkspacesView {
                    id: wsView
                    machine: pop.machine
                    showDetail: pop.layoutName !== "compact"
                    reversed: pop.flip
                    onJumped: pop.close()
                }
                HerdrTraceView {
                    zoom: pop.zoom
                    onJumped: pop.close()
                }
            }
        }

        HoverHandler { onHoveredChanged: pop.module.hoverDrawer = hovered }
        // a click anywhere inside pins the drawer open until Esc or a click outside
        TapHandler { onTapped: if (!pop.module.pinned) pop.module.pinned = true }
        focus: true
        Keys.onPressed: event => {
            const k = event.key
            if (k === Qt.Key_Escape) pop.close()
            else if (k === Qt.Key_J || k === Qt.Key_Down) wsView.move(pop.flip ? -1 : 1)
            else if (k === Qt.Key_K || k === Qt.Key_Up) wsView.move(pop.flip ? 1 : -1)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) wsView.activate()
            else if (k === Qt.Key_1) pop.tab = 0
            else if (k === Qt.Key_2) pop.tab = 1
            else return
            event.accepted = true
        }
    }

    // open: 160ms OutCubic slide out of the bar (render thread); none with reduced motion
    YAnimator {
        target: body
        from: pop.flip ? 8 : -8
        to: 0
        duration: Theme.animMs(160)
        easing.type: Easing.OutCubic
        running: true
    }
    Component.onDestruction: module.hoverDrawer = false
}
