import QtQuick
import qs.services

// The same action for pointer, accessibility and keyboard. Focus decoration never fills the control.
MouseArea {
    id: action
    property color focusInk: Theme.signal
    property bool pointerValid: true
    signal invoked()
    activeFocusOnTab: enabled && visible
    Accessible.role: Accessible.Button
    Accessible.onPressAction: invoked()
    onClicked: if (pointerValid) invoked()
    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) invoked(); event.accepted = true }
    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) invoked(); event.accepted = true }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) invoked(); event.accepted = true }
    Rectangle {
        anchors.fill: parent
        visible: action.activeFocus
        color: "transparent"
        border.width: 1
        border.color: action.focusInk
    }
}
