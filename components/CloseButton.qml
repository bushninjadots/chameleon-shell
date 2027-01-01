import QtQuick
import qs.services

// CloseButton — the one way out of every panel, always at the top right: a ✕ that answers to the mouse, Tab, Enter and Space.
// PanelHeader has it; a panel with a header of its own puts it there itself. `size` 24 beside other small buttons.
Rectangle {
    id: btn
    property real size: 28
    property string label: qsTr("Close")
    signal activated()

    implicitWidth: btn.size; implicitHeight: btn.size
    width: btn.size; height: btn.size
    radius: Theme.corner(6)
    color: area.containsMouse ? Theme.elevated : "transparent"
    border.width: 1
    border.color: btn.activeFocus ? Theme.signal : area.containsMouse ? Theme.outline : "transparent"
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: btn.label
    Accessible.onPressAction: btn.activated()
    Keys.onReturnPressed: btn.activated()
    Keys.onEnterPressed: btn.activated()
    Keys.onSpacePressed: btn.activated()
    LineIcon {
        anchors.centerIn: parent
        name: "close"; width: 12; height: 12
        color: area.containsMouse || btn.activeFocus ? Theme.text : Theme.textSecondary
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.activated()
    }
}
