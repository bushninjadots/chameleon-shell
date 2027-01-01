import QtQuick
import qs.services

// InUseMark — the small "In use" tag on the picture that is the wallpaper right now.
Rectangle {
    width: lbl.implicitWidth + 10; height: lbl.implicitHeight + 4
    radius: Theme.corner(3)
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
    border.width: 1; border.color: Theme.nominal
    Text { id: lbl; anchors.centerIn: parent; text: qsTr("In use"); color: Theme.nominal; font.family: Theme.font; font.pixelSize: Theme.sizeRead }
}
