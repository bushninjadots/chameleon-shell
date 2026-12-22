import QtQuick
import qs.services

// FocusRing — keyboard-focus halo shown around controls on visualFocus (adapted from qmlcn).
Rectangle {
    property bool shown: false
    property real controlRadius: Theme.corner(3)
    property real ringWidth: 2
    property color ringColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45)

    anchors.fill: parent
    anchors.margins: -ringWidth
    radius: controlRadius + ringWidth
    color: "transparent"
    border.width: ringWidth
    border.color: ringColor
    visible: ringWidth > 0 && opacity > 0.01
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(120) } }
}
