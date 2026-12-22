import QtQuick
import qs.services

// ReactorCloseChip — a 26 px ✕ that closes the reactor's shelf (focusable, named for screen readers).
Rectangle {
    id: chip
    required property var host
    signal picked()
    implicitWidth: 26
    implicitHeight: 26
    radius: Theme.corner(3)
    color: chipArea.containsMouse ? Theme.elevated : "transparent"
    border.width: 1
    border.color: chip.activeFocus ? Theme.signal : Theme.hairline
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Close")
    Accessible.onPressAction: chip.picked()
    Keys.onSpacePressed: chip.picked()
    Keys.onReturnPressed: chip.picked()
    Text {
        anchors.centerIn: parent
        text: "✕"
        color: chipArea.containsMouse ? Theme.text : Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: ReactorState.textSub
    }
    MouseArea { id: chipArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.picked() }
}
