import QtQuick
import QtQuick.Layouts
import qs.services

Item {
    id: card
    property string title: ""
    property string badge: ""
    property string description: ""
    property bool open: true
    default property alias body: controls.data

    Layout.fillWidth: true
    implicitHeight: headerBar.height + (open ? cardBody.implicitHeight + 8 : 0)
    Rectangle { width: parent.width; height: 1; color: Theme.hairline }

    Rectangle {
        id: headerBar
        width: parent.width
        height: 26
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: (card.open ? "Collapse " : "Expand ") + card.title
        Accessible.onPressAction: card.open = !card.open
        Keys.onEnterPressed: card.open = !card.open
        Keys.onReturnPressed: card.open = !card.open
        Keys.onSpacePressed: card.open = !card.open
        border.width: activeFocus ? 1 : 0
        border.color: Theme.signal
        color: hm.pressed ? Theme.surface : hm.containsMouse ? Theme.elevated : "transparent"
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 4
            spacing: 6
            // Theme.signal is focus/selection only: card titles stay in text, so the selected chip is the one orange thing
            CustomizerLabel { text: card.open ? "▾" : "▸"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
            CustomizerLabel { text: card.title; elide: Text.ElideRight; color: Theme.text; font.pixelSize: Theme.sizeMd; Layout.fillWidth: true }
            CustomizerLabel { visible: card.badge.length > 0; text: card.badge; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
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
        y: headerBar.height + 8
        width: parent.width
        spacing: 8
        CustomizerLabel {
            visible: card.description.length > 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font.weight: Font.Medium
            color: Theme.textSecondary
            text: card.description
        }
        ColumnLayout { id: controls; Layout.fillWidth: true; spacing: 8 }
    }
}
