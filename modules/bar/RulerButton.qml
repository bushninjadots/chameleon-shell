import QtQuick
import qs.services

Rectangle {
    id: button
    property string label
    property string hint: label
    property bool selected: false
    signal activated()
    implicitWidth: Math.max(24, caption.implicitWidth + 10)
    implicitHeight: 22
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: hint
    Accessible.onPressAction: if (enabled) activated()
    Keys.onSpacePressed: activated()
    Keys.onReturnPressed: activated()
    color: selected ? Theme.signal : hover.hovered ? Theme.elevated : Theme.base
    border.color: activeFocus ? Theme.text : Theme.hairline
    opacity: enabled ? 1 : 0.42

    Text {
        id: caption
        anchors.centerIn: parent
        text: button.label
        color: button.selected ? Theme.base : Theme.text
        font.family: Theme.font
        font.pixelSize: Theme.sizeSm
    }
    HoverHandler { id: hover }
    TapHandler { onTapped: button.activated() }
}
