import QtQuick
import qs.services
import "RelayGeom.js" as RG

// RelayRailPlay — the play / pause key in the vertical console's dip (RelayRail, left / right edge; right click: the
// Control Hub music panel). The workspace and CPU meter banks around it were removed in the pen trim.
Item {
    id: root

    required property var host
    required property var v                           // RG.vframe

    // ── play / pause in the dip ──
    Item {
        id: play
        objectName: "relay-play"
        readonly property bool hot: playMouse.containsMouse || activeFocus
        readonly property real room: Math.max(18, root.v.T - root.v.dip - 6)
        x: RG.vx(root.v, root.v.dip + 4, room); y: root.v.cx - 14
        width: room; height: 28
        opacity: root.host.bootIn(1000, 900)
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: (MprisService.hasPlayer ? MprisService.title : qsTr("No player")) + qsTr(", play or pause")
        Accessible.onPressAction: MprisService.togglePlay()
        Keys.onReturnPressed: MprisService.togglePlay()
        Keys.onEnterPressed: MprisService.togglePlay()
        Keys.onSpacePressed: MprisService.togglePlay()
        Rectangle {
            anchors.centerIn: parent
            width: 9; height: 9; rotation: 45
            color: MprisService.playing ? root.host.onInk : "transparent"
            border.width: 1
            border.color: play.hot || MprisService.playing ? root.host.onInk : Theme.muted
        }
        MouseArea {
            id: playMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => mouse.button === Qt.RightButton ? Ui.musicOpen = !Ui.musicOpen : MprisService.togglePlay()
        }
    }
}
