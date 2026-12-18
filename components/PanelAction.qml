import QtQuick
import qs.services

MouseArea {
    id: action

    property string label: ""
    signal activated()

    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: if (enabled) activated()
    Keys.onSpacePressed: activated()
    Keys.onReturnPressed: activated()
    Keys.onEnterPressed: activated()
    // Pointer activation must not leave the keyboard focus treatment behind.
    onClicked: activated()

    Rectangle {
        x: (action.width - width) / 2
        y: (action.height - height) / 2
        width: Math.min(action.width, action.parent?.width ?? action.width)
        height: Math.min(action.height, action.parent?.height ?? action.height)
        visible: action.activeFocus
        color: "transparent"
        border.width: 1
        border.color: Theme.signal
    }
}
