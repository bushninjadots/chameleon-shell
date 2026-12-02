pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.island
import qs.modules.bento

// InboxPopup — files received by the localgo receiver, newest first.
IslandPopup {
    id: root
    title: qsTr("INBOX // RECEIVED")
    meta: InboxService.receiving ? qsTr("%1 FILES").arg(InboxService.count) : qsTr("RECEIVER OFF")
    metaColor: InboxService.receiving ? Theme.textSecondary : Theme.warning
    panelW: 370

    function formatSize(bytes) {
        const n = Number(bytes) || 0
        if (n >= 1024 * 1024 * 1024) return (n / (1024 * 1024 * 1024)).toFixed(1) + "G"
        if (n >= 1024 * 1024) return (n / (1024 * 1024)).toFixed(1) + "M"
        if (n >= 1024) return Math.round(n / 1024) + "K"
        return n + "B"
    }

    Component.onCompleted: InboxService.refresh()

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 6

        BentoLabel {
            visible: !InboxService.receiving
            text: InboxService.status.length ? InboxService.status
                : qsTr("[!] RECEIVER OFF — start chameleon-inbox.service")
            color: Theme.warning
            font.pixelSize: Theme.sizeSm
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(count * 34, 300)
            clip: true
            spacing: 3
            model: InboxService.items

            delegate: RowLayout {
                id: row
                required property var modelData
                width: ListView.view.width
                height: 31
                spacing: 5

                LineIcon {
                    name: "download"
                    width: 12
                    height: 12
                    color: Theme.textSecondary
                }
                BentoLabel {
                    Layout.fillWidth: true
                    text: row.modelData.name
                    elide: Text.ElideMiddle
                    font.pixelSize: Theme.sizeSm
                }
                BentoLabel {
                    text: root.formatSize(row.modelData.size)
                    color: Theme.textSecondary
                    font.pixelSize: Theme.sizeXs
                }
                IslandButton {
                    text: qsTr("Open")
                    onActivated: InboxService.openItem(row.modelData)
                }
            }
        }

        BentoLabel {
            visible: InboxService.count === 0
            text: qsTr("Nothing received yet")
            color: Theme.textSecondary
            font.pixelSize: Theme.sizeSm
        }

        RowLayout {
            Layout.fillWidth: true
            IslandButton { text: qsTr("Open folder"); onActivated: InboxService.openFolder() }
            Item { Layout.fillWidth: true }
            BentoLabel {
                text: InboxService.receiving ? qsTr("RECEIVING") : qsTr("OFFLINE")
                color: InboxService.receiving ? Theme.nominal : Theme.warning
                font.pixelSize: Theme.sizeXs
            }
        }
    }
}
