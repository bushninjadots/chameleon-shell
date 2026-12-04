import QtQuick
import qs.components
import qs.services

// RelayRing — bracketed status circle of the desk HUD (sandbox .hw-ring): four corner brackets around a hairline
// circle, content centred inside.
Item {
    id: root
    default property alias content: inner.data
    implicitWidth: 98
    implicitHeight: 98

    CornerBrackets {
        anchors.fill: parent
        bracketSize: 10
        strokeWidth: 1
        chamfer: 0
        color: Theme.text
        opacity: 0.55
    }
    Rectangle {
        anchors.centerIn: parent
        width: 82; height: 82; radius: 41
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.55)
    }
    Column {
        id: inner
        anchors.centerIn: parent
        spacing: 4
    }
}
