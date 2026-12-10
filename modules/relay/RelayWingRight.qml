import QtQuick
import qs.services

// RelayWingRight — right wing (sandbox .rl-wing-r): the settings menu. The MSG / POWER / SYS / NET / MEM readouts and
// the charging hatch were removed in the pen trim.
Item {
    id: root

    required property var host

    Item {                                       // menu: SYS.CFG
        objectName: "relay-menu"
        anchors.right: parent.right; anchors.rightMargin: Theme.spaceXxs
        id: menu
        readonly property bool hot: menuMouse.containsMouse || activeFocus
        width: 44; height: 30
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Settings")
        Accessible.onPressAction: Ui.settingsOpen = !Ui.settingsOpen
        Keys.onReturnPressed: Ui.settingsOpen = !Ui.settingsOpen
        Keys.onSpacePressed: Ui.settingsOpen = !Ui.settingsOpen
        Column {
            x: 16; y: 6
            spacing: Theme.spaceXs
            Repeater {
                model: [20, 13, 20]
                Rectangle {
                    required property var modelData
                    width: modelData; height: 1.5
                    transformOrigin: Item.Left
                    scale: menu.hot ? 24 / modelData : 1
                    color: menu.hot ? root.host.onInk : Theme.text
                    Behavior on scale { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
                }
            }
        }
        MouseArea {
            id: menuMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Ui.settingsOpen = !Ui.settingsOpen
        }
    }
}
