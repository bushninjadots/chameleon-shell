import QtQuick
import QtQuick.Shapes
import qs.components
import qs.services

// RelayCentre — what hangs under the dip (sandbox .rl-track / .rl-badge): the now-playing line (click: play/pause,
// right click: Control Hub music panel, hover: audio card), a "MUSIC ›" button that opens the music panel, and the
// state badge — "◆ FOCUS LOCK ◆" in the accent while Do Not Disturb is on, "[!] LOW
// POWER" in warning ink between hazard stripes when the battery is critical.
Item {
    id: root

    required property var host
    readonly property var g: host.g

    function fmt(sec) { sec = Math.max(0, Math.floor(sec)); return Math.floor(sec / 60) + ":" + root.host.pad2(sec % 60) }

    // ── track ──
    Item {
        id: track
        readonly property bool hot: trackMouse.containsMouse || activeFocus
        x: root.g.cx - (width + 8 + musicBtn.width) / 2; y: root.host.yAt(root.g.dip + 6, height)
        width: trackRow.implicitWidth; height: 12
        opacity: root.host.bootIn(1000, 900)

        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: MprisService.hasPlayer ? qsTr("%1, play or pause").arg(MprisService.title) : qsTr("No player, play or pause")
        Accessible.onPressAction: MprisService.togglePlay()
        Keys.onReturnPressed: MprisService.togglePlay()
        Keys.onSpacePressed: MprisService.togglePlay()
        onActiveFocusChanged: activeFocus ? root.host.showCard("audio", track) : root.host.hideCard()

        Row {
            id: trackRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 5; height: 5; rotation: 45
                color: MprisService.playing ? root.host.onInk : Theme.muted
            }
            RelayMicro {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 260)
                font.letterSpacing: 1.4
                color: track.hot ? Theme.text : Theme.muted
                text: MprisService.hasPlayer ? MprisService.title + " · " + root.fmt(MprisService.position) : "NO SIGNAL · --:--"
            }
        }
        MouseArea {
            id: trackMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => mouse.button === Qt.RightButton ? Ui.openHub("music") : MprisService.togglePlay()
            onContainsMouseChanged: containsMouse ? root.host.showCard("audio", track) : root.host.hideCard()
        }
    }
    RelayLink {
        id: musicBtn
        objectName: "relay-music"
        host: root.host
        x: track.x + track.width + 8; y: track.y + (track.height - height) / 2
        opacity: track.opacity
        text: "MUSIC ›"
        accessibleName: qsTr("Open the music panel")
        onClicked: Ui.openHub("music")
    }

    // ── state badge ──
    Item {
        id: badge
        readonly property bool on: root.host.critical || root.host.focusLock
        readonly property color ink: root.host.critical ? Theme.warning : Theme.signal
        x: root.g.cx - width / 2; y: root.host.yAt(root.g.dip + 22, height)
        width: badgeText.implicitWidth + 28; height: 17
        opacity: on ? 1 : 0
        scale: on ? 1 : 0.8
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }

        Accessible.role: Accessible.AlertMessage
        Accessible.name: badgeText.text

        Shape {                                       // chevron plate: clip-path polygon in the sandbox
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: badge.ink
                strokeColor: "transparent"
                startX: 8; startY: 0
                PathLine { x: badge.width - 8; y: 0 }
                PathLine { x: badge.width; y: badge.height / 2 }
                PathLine { x: badge.width - 8; y: badge.height }
                PathLine { x: 8; y: badge.height }
                PathLine { x: 0; y: badge.height / 2 }
                PathLine { x: 8; y: 0 }
            }
        }
        Text {
            id: badgeText
            anchors.centerIn: parent
            text: root.host.critical ? "[!] LOW POWER" : "◆ FOCUS LOCK ◆"
            color: Theme.base
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.sizeMd
            font.weight: Font.Bold
            font.letterSpacing: 3.3
        }
        HazardBar {                                   // faults always carry stripes
            visible: root.host.critical
            variant: "warning"
            width: 26; height: 7
            anchors.right: parent.left; anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
        }
        HazardBar {
            visible: root.host.critical
            variant: "warning"
            width: 26; height: 7
            anchors.left: parent.right; anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
