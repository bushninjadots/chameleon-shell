import QtQuick
import QtQuick.Shapes
import qs.components
import qs.services
import "RelayGeom.js" as RG

// RelayRail — the Overcast Relay console stood on its side (left / right edge; no sandbox original): the hairline wing
// runs along the screen edge and steps in to the console floor around the middle, where the waveform dip holds the
// play key (RelayRailPlay). Above the console: launcher emblem, the dot-matrix clock in two lines, date and state badge;
// below it: MUSIC and CFG. The meter banks, target and readouts were removed in the pen trim.
// Mirrors for the right edge through RG.vx. host = RelayBarContent.
Item {
    id: root

    required property var host
    readonly property var v: RG.vframe(height, width, host.atRight)
    readonly property real inner: v.cW + 8            // wing content starts this far from the screen edge
    readonly property real colW: Math.max(24, width - inner - 4)
    readonly property real colX: RG.vx(v, inner, colW)
    readonly property real topRoom: v.cL - v.sl - 12
    readonly property real botY: v.cR + v.sl + 8
    readonly property real botRoom: height - botY - 4
    readonly property string fmt: ShellState.layout.clockFormat || "hh:mm AP"
    readonly property bool twelve: /ap/i.test(fmt)
    readonly property string wingPath: RG.svg(RG.vwingPoints(v))
    readonly property real len: Math.max(1, RG.length(RG.vwingPoints(v)))
    readonly property real draw: { const t = host.bootIn(0, 1400); return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2 }

    // ── silhouette: wing + vernier ticks ──
    Shape {
        anchors.fill: parent
        ShapePath {
            strokeColor: root.host.focusLock ? root.host.a(Theme.signal, 0.28) : "transparent"
            strokeWidth: 4
            fillColor: "transparent"
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: root.wingPath }
        }
        ShapePath {
            strokeColor: root.host.lineInk
            strokeWidth: 1.3
            fillColor: "transparent"
            joinStyle: ShapePath.MiterJoin
            strokeStyle: root.draw < 1 ? ShapePath.DashLine : ShapePath.SolidLine
            dashPattern: [root.len / 1.3, root.len / 1.3]
            dashOffset: (1 - root.draw) * root.len / 1.3
            PathSvg { path: root.wingPath }
        }
        ShapePath {
            strokeColor: root.host.dimInk
            strokeWidth: 1
            fillColor: "transparent"
            PathSvg {
                path: {
                    const v = root.v, x = RG.vx(v, v.cW), s = v.right ? -1 : 1
                    let d = ""
                    for (let y = 0; y < v.cL - v.sl - 8; y += 10) d += "M" + x + " " + y + "h" + s * (y % 100 === 0 ? 5 : 2)
                    for (let y = v.L; y > v.cR + v.sl + 8; y -= 10) d += "M" + x + " " + y + "h" + s * ((v.L - y) % 100 === 0 ? 5 : 2)
                    return d
                }
            }
        }
    }
    RelayWave { host: root.host; rail: root.v; width: root.width; height: root.height }
    RelayRailPlay { host: root.host; v: root.v; width: root.width; height: root.height }

    // ── above the console ──
    Column {
        id: top
        x: root.colX; y: 4
        width: root.colW
        spacing: 8
        opacity: root.host.bootIn(1000, 900)

        Item {                                         // emblem: launcher
            id: emblem
            readonly property bool hot: emblemMouse.containsMouse || activeFocus
            width: 30; height: 30
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Open the launcher")
            Accessible.onPressAction: root.host.toggleLauncher()
            Keys.onReturnPressed: root.host.toggleLauncher()
            Keys.onSpacePressed: root.host.toggleLauncher()
            Shape {
                anchors.centerIn: parent
                width: 24; height: 24
                rotation: emblem.hot ? 45 : 0
                Behavior on rotation { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: emblem.hot ? root.host.onInk : Theme.text
                    strokeWidth: 1.1
                    fillColor: "transparent"
                    PathAngleArc { centerX: 12; centerY: 12; radiusX: 8.5; radiusY: 8.5; startAngle: 0; sweepAngle: 360 }
                    PathSvg { path: "M12 1.5V22.5M7 12H17" }
                }
            }
            MouseArea { id: emblemMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.host.toggleLauncher() }
        }
        Column {                                       // clock: hours over minutes, unit block, date
            id: clock
            width: parent.width
            spacing: 2
            activeFocusOnTab: true
            objectName: "relay-clock"
            readonly property bool hot: clockHover.hovered || activeFocus
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Time %1. Opens the Control Hub calendar").arg(Qt.formatTime(root.host.now, root.twelve ? "hh:mm AP" : "HH:mm"))
            Accessible.onPressAction: Ui.openHub("")
            Keys.onReturnPressed: Ui.openHub("")
            Keys.onSpacePressed: Ui.openHub("")
            // dot-matrix clock (components/DotMatrixText): hours over minutes
            DotMatrixText { text: root.twelve ? Qt.formatTime(root.host.now, "hh AP").replace(/\s*[AaPp][Mm]$/, "") : Qt.formatTime(root.host.now, "HH"); dot: 3; gap: 1.2; onColor: clock.hot ? root.host.onInk : Theme.text }
            DotMatrixText { text: Qt.formatTime(root.host.now, "mm"); dot: 3; gap: 1.2; onColor: clock.hot ? root.host.onInk : Theme.text }
            Rectangle {
                width: unit.implicitWidth + 8; height: unit.implicitHeight + 2
                color: root.host.onInk
                Text {
                    id: unit
                    anchors.centerIn: parent
                    text: root.twelve ? Qt.formatTime(root.host.now, "AP").toUpperCase() : "HRS"
                    color: Theme.base
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
                }
            }
            RelayMicro { width: parent.width; text: Qt.formatDate(root.host.now, "ddd dd MMM") }
            HoverHandler { id: clockHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Ui.openHub("") }
        }
        Rectangle {                                    // state badge: focus lock (signal) / low power (warning + stripes)
            visible: root.host.critical || root.host.focusLock
            width: parent.width; height: badgeCol.implicitHeight + 6
            color: root.host.critical ? Theme.warning : Theme.signal
            Accessible.role: Accessible.AlertMessage
            Accessible.name: root.host.critical ? qsTr("Low power") : qsTr("Focus lock")
            Column {
                id: badgeCol
                anchors.centerIn: parent
                spacing: 2
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.host.critical ? "[!] LOW" : "◆ FOCUS"
                    color: Theme.base
                    font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 1.2
                }
                HazardBar { visible: root.host.critical; variant: "warning"; width: 30; height: 5; anchors.horizontalCenter: parent.horizontalCenter }
            }
        }
    }

    // ── below the console: readouts, most important first; the tail drops when the edge is short ──
    Column {
        id: bot
        objectName: "relayRailLinks"
        x: root.colX; y: root.botY
        width: root.colW
        opacity: root.host.bootIn(1000, 900)

        Item { width: 1; height: 8 }
        Flow {
            width: parent.width
            spacing: 4
            RelayLink { objectName: "relay-music"; host: root.host; text: "MUSIC ›"; accessibleName: qsTr("Open the music panel"); onClicked: Ui.openHub("music") }
            RelayLink { host: root.host; text: "CFG"; accessibleName: qsTr("Settings"); onClicked: Ui.settingsOpen = !Ui.settingsOpen }
        }
    }
}
