import QtQuick
import qs.services

// FocusRing — the soft line round a control that has the keyboard. Put it inside the control: it lies just outside its
// edge, and follows the control's corners through controlRadius.
Rectangle {
    id: ring

    property bool shown: false
    property real controlRadius: Theme.corner(3)
    property real ringWidth: 2
    property color ringColor: Qt.alpha(Theme.signal, 0.45)

    anchors { fill: parent; margins: -ringWidth }
    radius: controlRadius + ringWidth
    color: "transparent"
    border { width: ring.ringWidth; color: ring.ringColor }

    opacity: shown ? 1 : 0
    visible: opacity > 0.01 && ringWidth > 0
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(120) } }
}
