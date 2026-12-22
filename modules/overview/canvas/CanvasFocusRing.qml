import QtQuick
import qs.services

// CanvasFocusRing — keyboard focus outline for an overview control; place it inside the focusable item.
Rectangle {
    anchors { fill: parent; margins: -3 }
    visible: parent ? parent.activeFocus : false
    color: "transparent"
    border.width: 2
    border.color: Theme.signal
    radius: Theme.corner(2)
    Accessible.ignored: true
}
