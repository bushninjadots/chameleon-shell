import QtQuick
import qs.services

// Kbd — compact shortcut keycap badge with hairline border (adapted from qmlcn).
Rectangle {
    id: kbd

    property string text: ""
    property color foregroundColor: Theme.textSecondary
    property int pixelSize: Theme.sizeXs

    implicitWidth: Math.max(implicitHeight, lbl.implicitWidth + 8)
    implicitHeight: Math.round(Theme.sizeRead * 1.75)
    radius: Theme.corner(2)
    Accessible.role: Accessible.StaticText
    Accessible.name: text
    color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.06)
    border.width: 1
    border.color: Theme.hairline

    Text {
        id: lbl
        anchors.centerIn: parent
        text: kbd.text
        textFormat: Text.PlainText
        color: kbd.foregroundColor
        font {
            family: Theme.fontMono
            pixelSize: kbd.pixelSize
            features: Theme.fontFeatures
        }
    }
}
