import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components

// RelayWingLeft — left wing (sandbox .rl-wing-l): launcher emblem, the dot-matrix clock (components/DotMatrixText) with
// its unit block and local date (click: the Control Hub home with the calendar), the target readout (focused window class, workspace index, window count) and a dot grid.
Item {
    id: root

    required property var host
    readonly property string fmt: ShellState.layout.clockFormat || "hh:mm AP"
    readonly property bool twelve: /ap/i.test(fmt)
    // Qt gives a 12-hour "hh" only when the same format carries AP: format with it, then drop the suffix (shown in `unit`)
    readonly property string clockText: twelve ? Qt.formatTime(host.now, "hh:mm AP").replace(/\s*[AaPp][Mm]$/, "") : Qt.formatTime(host.now, "HH:mm")
    readonly property string unit: twelve ? Qt.formatTime(host.now, "AP").toUpperCase() : "HRS"

    // ── emblem: opens the launcher ──
    Item {
        id: emblem
        readonly property bool hot: emblemMouse.containsMouse || activeFocus
        x: 4; width: 34; height: 34
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Launcher")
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
            }
            ShapePath {
                strokeColor: emblem.hot ? root.host.onInk : Theme.text
                strokeWidth: 1.1
                fillColor: "transparent"
                PathSvg { path: "M12 1.5V22.5M7 12H17" }
            }
        }
        MouseArea {
            id: emblemMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.host.toggleLauncher()
        }
    }

    // ── clock ──
    Item {
        id: clock
        objectName: "relay-clock"
        readonly property bool hot: clockMouse.containsMouse || activeFocus
        x: emblem.x + emblem.width + 22
        width: Math.max(clockRow.implicitWidth, date.implicitWidth); height: clockRow.height + 5 + date.height
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Time %1. Opens the Control Hub calendar").arg(root.clockText)
        Accessible.onPressAction: Ui.openHub("")
        Keys.onReturnPressed: Ui.openHub("")
        Keys.onSpacePressed: Ui.openHub("")

        Row {
            id: clockRow
            spacing: 6
            DotMatrixText {                         // 7 dots tall: 28 px on a thin bar, 38 px otherwise
                text: root.clockText
                dot: root.host.barH < 90 ? 3 : 4
                gap: root.host.barH < 90 ? 1.2 : 1.6
                onColor: clock.hot ? root.host.onInk : Theme.text
                sepColor: root.host.onInk
            }
            Rectangle {
                anchors.bottom: parent.bottom; anchors.bottomMargin: 3
                width: unitText.implicitWidth + 8; height: unitText.implicitHeight + 2
                color: root.host.onInk
                Text {
                    id: unitText
                    anchors.centerIn: parent
                    text: root.unit
                    color: Theme.base
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.sizeSm
                    font.weight: Font.Bold
                    font.letterSpacing: 1.1
                }
            }
        }
        RelayMicro {
            id: date
            y: clockRow.height + 5
            text: "LOCAL // " + Qt.formatDate(root.host.now, "ddd dd MMM")
        }
        MouseArea {
            id: clockMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Ui.openHub("")
        }
    }

    // ── target ──
    Column {
        id: tgt
        x: clock.x + clock.width + 22
        width: Math.max(0, dots.x - 22 - x)
        spacing: 3
        topPadding: 2
        RelayMicro { text: "TGT //" }
        RelayReadout {
            text: root.host.node
            family: Theme.fontDisplay
            pixelSize: Theme.sizeXl
            spacing: 2.2
            maxWidth: tgt.width
        }
        RelayMicro {
            width: Math.min(implicitWidth, tgt.width)
            text: "NODE " + root.host.pad2(root.host.activeWs) + " / " + root.host.pad2(root.host.wsCount)
                  + " · " + root.host.windowsOn(root.host.activeWs) + " PROC"
        }
    }

    // ── dot grid: 6 × 2, every third dot muted, the seventh in the accent ──
    Grid {
        id: dots
        x: root.width - width - 4; y: 6
        columns: 6
        spacing: 3
        Repeater {
            model: 12
            Rectangle {
                required property int index
                width: 4; height: 4
                color: index === 6 ? root.host.onInk : (index + 1) % 3 === 0 ? Theme.muted : root.host.dimInk
            }
        }
    }
}
