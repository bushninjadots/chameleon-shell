import QtQuick
import QtQuick.Layouts
import qs.services

Rectangle {
    id: ch
    property string text: ""
    property bool active: false
    signal picked()

    Layout.fillWidth: true
    implicitHeight: 19
    color: active ? Theme.signal : (m.containsMouse ? Theme.elevated : Theme.base)
    border.width: active ? 0 : 1
    border.color: Theme.hairline

    CustomizerLabel {
        anchors.centerIn: parent
        text: ch.text
        color: ch.active ? Theme.base : Theme.muted
        font.pixelSize: Theme.sizeXs
    }
    MouseArea {
        id: m
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ch.picked()
    }
}
