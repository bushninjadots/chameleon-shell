import QtQuick
import QtQuick.Layouts
import qs.services

Rectangle {
    id: card
    property string title: ""
    property string badge: ""
    property string description: ""
    property bool open: true
    default property alias body: controls.data

    Layout.fillWidth: true
    implicitHeight: headerBar.height + (open ? cardBody.implicitHeight + 14 : 0)
    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.55)
    border.width: 1
    border.color: Theme.hairline

    Rectangle {
        id: headerBar
        width: parent.width
        height: 24
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: (card.open ? "Collapse " : "Expand ") + card.title
        Accessible.onPressAction: card.open = !card.open
        Keys.onReturnPressed: card.open = !card.open
        Keys.onSpacePressed: card.open = !card.open
        border.width: activeFocus ? 1 : 0
        border.color: Theme.text
        color: hm.containsMouse ? Theme.elevated : Theme.base
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 6
            // Theme.signal is focus/selection only: card titles stay in text, so the selected chip is the one orange thing
            CustomizerLabel { text: card.open ? "▾" : "▸"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
            CustomizerLabel { text: card.title; elide: Text.ElideRight; color: Theme.text; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
            CustomizerLabel { visible: card.badge.length > 0; text: card.badge; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        }
        MouseArea {
            id: hm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { headerBar.forceActiveFocus(Qt.MouseFocusReason); card.open = !card.open }
        }
    }

    ColumnLayout {
        id: cardBody
        visible: card.open
        x: 8
        y: headerBar.height + 7
        width: parent.width - 16
        spacing: 7
        CustomizerLabel {
            visible: card.description.length > 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font.weight: Font.Medium
            color: Theme.textSecondary
            text: card.description
        }
        ColumnLayout { id: controls; Layout.fillWidth: true; spacing: 7 }
    }
}
