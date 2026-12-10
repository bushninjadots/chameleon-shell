import QtQuick
import qs.services

// PanelHeader — the one header every overlay uses (audit V-5 / V-7): a mono eyebrow (`SYS.POWER`), a title, and a
// 24 px close button on the right. `closeVisible: false` for surfaces that close only by their own action.
Item {
    id: hdr
    property string eyebrow: ""
    property string title: ""
    property bool alert: false               // eyebrow turns amber with [!] (faults only)
    property bool closeVisible: true
    signal closeRequested()

    implicitWidth: textCol.implicitWidth + (hdr.closeVisible ? 32 : 0)
    implicitHeight: Math.max(textCol.implicitHeight, 24)

    Column {
        id: textCol
        anchors.left: parent.left
        anchors.right: closeBtn.visible ? closeBtn.left : parent.right
        anchors.rightMargin: closeBtn.visible ? 8 : 0
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spaceXxs
        Text {
            visible: hdr.eyebrow.length > 0
            width: parent.width
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: (hdr.alert ? "[!] " : "") + hdr.eyebrow
            color: hdr.alert ? Theme.warningInk : Theme.textSecondary
            font.family: Theme.font; font.features: Theme.fontFeatures
            font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.8
        }
        Text {
            visible: hdr.title.length > 0
            width: parent.width
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: hdr.title
            color: Theme.text
            font.family: Theme.font; font.features: Theme.fontFeatures
            font.pixelSize: Theme.sizeLg; font.weight: Font.Bold
        }
    }

    Rectangle {
        id: closeBtn
        visible: hdr.closeVisible
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 24; height: 24
        radius: Math.min(4, width / 2)
        color: closeArea.containsMouse ? Theme.elevated : "transparent"
        border.width: 1
        border.color: closeBtn.activeFocus ? Theme.signal : Theme.hairline
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Close")
        Accessible.onPressAction: hdr.closeRequested()
        Keys.onReturnPressed: hdr.closeRequested()
        Keys.onSpacePressed: hdr.closeRequested()
        Text {
            anchors.centerIn: parent
            text: "✕"
            color: closeArea.containsMouse ? Theme.text : Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: Theme.sizeMd
        }
        MouseArea {
            id: closeArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: hdr.closeRequested()
        }
    }
}
