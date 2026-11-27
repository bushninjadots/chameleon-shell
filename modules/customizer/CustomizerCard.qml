import QtQuick
import QtQuick.Layouts
import qs.services

Rectangle {
    id: card
    property string title: ""
    property string badge: ""
    property bool open: true
    default property alias body: cardBody.data

    Layout.fillWidth: true
    implicitHeight: headerBar.height + (open ? cardBody.implicitHeight + 14 : 0)
    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.55)
    border.width: 1
    border.color: Theme.hairline

    Rectangle {
        id: headerBar
        width: parent.width
        height: 22
        color: hm.containsMouse ? Theme.elevated : Theme.base
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 6
            CustomizerLabel { text: card.open ? "▾" : "▸"; color: Theme.signal; font.pixelSize: Theme.sizeXs }
            CustomizerLabel { text: card.title; color: Theme.signal; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
            CustomizerLabel { visible: card.badge.length > 0; text: card.badge; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        }
        MouseArea {
            id: hm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: card.open = !card.open
        }
    }

    ColumnLayout {
        id: cardBody
        visible: card.open
        x: 8
        y: headerBar.height + 7
        width: parent.width - 16
        spacing: 7
    }
}
