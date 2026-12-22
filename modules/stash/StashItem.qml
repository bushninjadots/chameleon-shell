pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.island
import qs.modules.bento

RowLayout {
    id: root
    required property var modelData
    spacing: 4
    Accessible.role: Accessible.ListItem
    Accessible.name: root.modelData.name
    Accessible.description: qsTr("Drag to drop it somewhere; right-click for more")

    Item {
        id: handle
        Layout.fillWidth: true
        implicitHeight: 32

        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.mimeData: root.modelData.kind === "text" ? { "text/plain": root.modelData.value }
            : { "text/uri-list": root.modelData.value + "\r\n" }
        Drag.active: drag.active

        InkPointerReaction { radius: Theme.corner(6) }
        RowLayout {
            anchors.fill: parent
            Image {
                visible: root.modelData.kind === "file" && root.modelData.mime.startsWith("image/")
                source: visible ? root.modelData.value : ""
                sourceSize.width: 30
                sourceSize.height: 30
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
            }
            BentoLabel {
                text: root.modelData.name
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
        }
        DragHandler { id: drag; target: null }
    }

    IslandButton {
        text: root.modelData.kind === "text" ? qsTr("Read") : qsTr("Open")
        onActivated: {
            if (root.modelData.kind === "text") note.active = true
            else StashService.openItem(root.modelData)
        }
    }
    IslandButton { text: qsTr("Copy"); onActivated: StashService.copy(root.modelData) }
    IslandButton {
        text: confirmRemove.running ? qsTr("Remove?") : "×"
        label: qsTr("Remove %1").arg(root.modelData.name)
        enabled: !StashService.busy
        onActivated: {
            if (confirmRemove.running) StashService.run("remove", root.modelData.id)
            else confirmRemove.start()
        }
        Timer { id: confirmRemove; interval: 3000 }
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: (point, button) => {
            menu.x = point.position.x
            menu.y = point.position.y
            menu.open()
        }
    }

    Controls.Menu {
        id: menu
        font.family: Theme.font
        font.pixelSize: Theme.sizeSm
        palette.window: Theme.surface
        palette.windowText: Theme.text
        palette.text: Theme.text
        palette.highlight: Theme.elevated
        palette.highlightedText: Theme.text
        palette.light: Theme.elevated
        palette.mid: Theme.hairline
        palette.dark: Theme.base
        background: Rectangle {
            color: Theme.surface
            border.width: 1
            border.color: Theme.hairline
            radius: Theme.corner(3)
        }
        Controls.MenuItem {
            text: qsTr("SEND TO PHONE")
            onTriggered: PhoneSendService.sendItem(root.modelData)
        }
        Controls.MenuItem {
            text: qsTr("COPY")
            onTriggered: StashService.copy(root.modelData)
        }
    }

    Loader {
        id: note
        active: false
        sourceComponent: Window {
            visible: true
            title: qsTr("Stashed text")
            width: 400
            height: 240
            color: Theme.base
            onClosing: Qt.callLater(() => { note.active = false })
            Flickable {
                anchors.fill: parent
                anchors.margins: 12
                contentHeight: noteText.implicitHeight
                clip: true
                TextEdit {
                    id: noteText
                    width: parent.width
                    text: root.modelData.value
                    textFormat: TextEdit.PlainText
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeMd
                }
            }
        }
    }
}
