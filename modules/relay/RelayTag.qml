import QtQuick
import qs.services

// RelayTag — keybind tag under a meter bank (sandbox .rl-tag): outlined label + filled key block, inverts on hover,
// "fires" (a quick scale pop) when used.
Item {
    id: root

    property string label: ""
    property string keys: ""
    property color ink: Theme.nominal
    signal activated()

    readonly property bool hot: mouse.containsMouse || activeFocus
    implicitWidth: row.implicitWidth + 2
    implicitHeight: 17

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: root.label + " (" + root.keys + ")"
    Accessible.onPressAction: root.fire()
    Keys.onReturnPressed: root.fire()
    Keys.onSpacePressed: root.fire()

    function fire() {
        root.activated()
        if (Theme.animMs(450) > 0) pop.restart()
    }

    Rectangle {
        anchors.fill: parent
        color: root.hot ? root.ink : Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.08)
        border.width: 1
        border.color: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.6)
        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
    }
    Row {
        id: row
        x: 7
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: root.hot ? Theme.base : root.ink
            font.family: Theme.fontMono
            font.pixelSize: Theme.sizeSm
            font.weight: Font.DemiBold
            font.letterSpacing: 1.3
            font.capitalization: Font.AllUppercase
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: kbd.implicitWidth + 8
            height: 13
            color: root.hot ? Theme.base : root.ink
            Text {
                id: kbd
                anchors.centerIn: parent
                text: root.keys
                color: root.hot ? root.ink : Theme.base
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeXs
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.fire()
    }
    SequentialAnimation {
        id: pop
        NumberAnimation { target: root; property: "scale"; to: 1.12; duration: Theme.animMs(135); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "scale"; to: 1; duration: Theme.animMs(315); easing.type: Easing.OutCubic }
    }
}
