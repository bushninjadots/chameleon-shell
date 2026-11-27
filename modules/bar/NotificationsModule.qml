import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// NotificationsModule — bar trigger for NotificationsDrawer ("[NTF // 03]", signal badge when unread, muted/crossed when DND).
// Left-click toggles NotificationsDrawer; right-click toggles DND.
Module {
    id: root

    readonly property int count: NotificationService.unreadCount
    readonly property bool dnd: NotificationService.dnd
    readonly property string paddedCount: String(Math.min(99, count)).padStart(2, "0")

    implicitWidth: row.implicitWidth

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5

        BarLabel {
            visible: root.density !== "icon"
            text: root.dnd ? "[NTF // DND]" : "[NTF //"
            baseColor: root.dnd ? Theme.muted : (root.count > 0 ? Theme.text : Theme.muted)
            font.pixelSize: Theme.sizeSm
            font.strikeout: root.dnd
            strong: true
            anchors.verticalCenter: parent.verticalCenter
        }

        // Unread count badge (vermilion signal pill when unread > 0 and not DND)
        Rectangle {
            visible: !root.dnd && (root.count > 0 || root.density === "icon")
            width: Math.max(18, countLbl.implicitWidth + 6)
            height: 14
            color: root.count > 0 ? root.accentColor : Theme.elevated
            anchors.verticalCenter: parent.verticalCenter

            BarLabel {
                id: countLbl
                anchors.centerIn: parent
                text: root.paddedCount
                ignoreTextOverride: root.count > 0
                baseColor: root.count > 0 ? Theme.base : Theme.muted
                font.pixelSize: Theme.sizeXs
                strong: true
            }
        }

        // Zero-unread quiet digits in compact/full mode
        BarLabel {
            visible: !root.dnd && root.count === 0 && root.density !== "icon"
            text: "00]"
            baseColor: Theme.muted
            font.pixelSize: Theme.sizeSm
            strong: true
            anchors.verticalCenter: parent.verticalCenter
        }

        BarLabel {
            visible: !root.dnd && root.count > 0 && root.density !== "icon"
            text: "]"
            baseColor: Theme.text
            font.pixelSize: Theme.sizeSm
            strong: true
            anchors.verticalCenter: parent.verticalCenter
        }

        // Icon-mode DND indicator
        BarLabel {
            visible: root.dnd && root.density === "icon"
            text: "DND"
            baseColor: Theme.muted
            font.pixelSize: Theme.sizeXs
            font.strikeout: true
            strong: true
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (e) => {
            if (e.button === Qt.RightButton) {
                NotificationService.setDnd(!NotificationService.dnd)
            } else {
                if (root.bar) {
                    root.bar.drawerOpen = false
                    root.bar.connOpen = false
                    root.bar.mixerOpen = false
                }
                Ui.notificationsOpen = !Ui.notificationsOpen
            }
        }
    }
}
