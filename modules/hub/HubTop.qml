pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// HubTop — the hub's top bar (sandbox .hub-top): display-face title, jump buttons Apps / Workspaces / Wallpapers
// (each closes the hub first, then opens its surface), and a close button behind a hairline. Labels drop to glyphs
// in the one-column layout.
Item {
    id: top
    required property var host
    readonly property bool narrow: top.host.mode === 1

    implicitHeight: 48
    height: implicitHeight

    HubText {
        id: title
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, top.width - tools.width - 12)
        text: qsTr("Control centre")
        font.family: Theme.fontDisplay
        font.pixelSize: top.narrow ? Theme.sizeXl * 2 : Theme.sizeXl * 2.6
        font.weight: Font.Bold
        font.letterSpacing: -1
        Accessible.role: Accessible.Heading
    }

    Row {
        id: tools
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: top.narrow ? 3 : Math.max(5, Math.min(18, top.width * 0.0125))

        Repeater {
            model: [
                { key: "apps", icon: "grid", text: qsTr("Apps") },
                { key: "workspaces", icon: "layers", text: qsTr("Workspaces") },
                { key: "wallpapers", icon: "image", text: qsTr("Wallpapers") }
            ]
            HubButton {
                required property var modelData
                anchors.verticalCenter: parent.verticalCenter
                icon: modelData.icon
                text: top.narrow ? "" : modelData.text
                label: modelData.text
                onClicked: top.host.jump(modelData.key)
            }
        }
        Rectangle { width: 1; height: 26; color: Theme.hairline; anchors.verticalCenter: parent.verticalCenter }
        HubButton {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 35; implicitHeight: 35
            icon: "close"; iconSize: 18
            label: qsTr("Close control centre")
            onClicked: top.host.closeRequested()
        }
    }
}
