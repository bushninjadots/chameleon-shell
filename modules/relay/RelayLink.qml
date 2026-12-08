import QtQuick
import qs.services

// RelayLink — a micro-label button (track "MUSIC ›", the rail's small actions): outlined hairline that fills with the
// accent on hover / keyboard focus. Tab reachable, Return / Space activate.
Item {
    id: root

    required property var host
    property string text: ""
    property string accessibleName: text
    signal clicked()

    readonly property bool hot: mouse.containsMouse || activeFocus
    implicitWidth: label.implicitWidth + 10
    implicitHeight: Math.max(24, label.implicitHeight + 4)
    width: implicitWidth
    height: implicitHeight

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: root.accessibleName
    Accessible.onPressAction: root.clicked()
    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed: root.clicked()
    Keys.onSpacePressed: root.clicked()

    Rectangle {
        anchors.fill: parent
        color: root.hot ? root.host.onInk : "transparent"
        border.width: 1
        border.color: root.hot ? root.host.onInk : root.host.dimInk
        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
    }
    RelayMicro {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.hot ? Theme.base : Theme.textSecondary
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
