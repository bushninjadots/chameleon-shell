import QtQuick
import qs.services

// InkwellChip — a small worded button under the wheel's middle row.
Rectangle {
    id: chip
    property string text: ""
    signal picked()
    implicitWidth: name.implicitWidth + 22
    implicitHeight: 28
    radius: Theme.corner(8)
    color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, area.pressed ? 0.2 : area.containsMouse ? 0.14 : 0.07)
    border.width: chip.activeFocus ? 2 : 1
    border.color: chip.activeFocus ? Theme.signal : Theme.hairline
    activeFocusOnTab: chip.visible && chip.enabled
    Accessible.role: Accessible.Button
    Accessible.name: chip.text
    Accessible.onPressAction: chip.picked()
    Keys.onSpacePressed: chip.picked()
    Keys.onReturnPressed: chip.picked()
    Text {
        id: name
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: chip.text
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: InkwellState.textSub
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.picked() }
}
