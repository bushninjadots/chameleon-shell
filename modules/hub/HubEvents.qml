pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// HubEvents — notifications (sandbox .hub-notifications) from NotificationService: the unread count, the four
// newest live notifications (app, time, summary, body; critical ones carry a [!] in warning ink), a per-row dismiss
// and "Clear all". The sandbox only marked events read; the shell's history drops a dismissed entry instead.
// "Open event history" closes the hub and opens the notification drawer (Ui.notificationsOpen).
HubSection {
    id: ev
    required property var host

    faultline: ev.host.faultline
    title: qsTr("Notifications")

    readonly property var items: (NotificationService.activeNotifications || []).slice(0, 4)
    readonly property int unread: NotificationService.unreadCount

    titleExtra: HubText {
        visible: ev.unread > 0
        text: String(ev.unread)
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeLg
        font.weight: Font.DemiBold
        Accessible.name: qsTr("%1 unread").arg(ev.unread)
    }
    headerRight: HubButton {
        text: qsTr("Clear all")
        pixelSize: Theme.sizeMd
        label: qsTr("Dismiss all notifications")
        enabled: ev.unread > 0
        onClicked: NotificationService.dismissAll()
    }

    Item { width: 1; height: 4 }
    HubText {
        visible: ev.items.length === 0
        topPadding: 10; bottomPadding: 10
        text: NotificationService.dnd ? qsTr("Focus is on — nothing new") : qsTr("No notifications yet")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeLg
    }
    Repeater {
        model: ev.items
        Item {
            id: row
            required property var modelData
            readonly property bool critical: row.modelData.urgency === "critical"
            width: ev.width - ev.pad * 2
            height: col.implicitHeight + 20
            HubIcon {
                y: 13
                width: 17; height: 17
                name: "bell"
                color: Theme.textSecondary
            }
            Column {
                id: col
                x: 27; y: 10
                width: row.width - 27 - 30
                spacing: 3
                Item {
                    width: parent.width
                    height: app.implicitHeight
                    HubText {
                        id: app
                        width: parent.width - time.width - 9
                        text: row.modelData.appName || qsTr("Notification")
                        color: Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.sizeSm
                    }
                    HubText {
                        id: time
                        anchors.right: parent.right
                        text: NotificationService.formatTime(row.modelData.timestamp)
                        color: Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.sizeSm
                    }
                }
                Row {
                    width: parent.width
                    spacing: 5
                    HubText {
                        visible: row.critical
                        text: "[!]"
                        color: Theme.warning
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.sizeLg
                        font.weight: Font.Bold
                    }
                    HubText {
                        width: parent.width - (row.critical ? 30 : 0)
                        text: row.modelData.summary || ""
                        font.pixelSize: Theme.sizeLg
                        font.weight: Font.DemiBold
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                    }
                }
                HubText {
                    visible: text !== ""
                    width: parent.width
                    text: String(row.modelData.body || "").replace(/<[^>]*>/g, "")
                    color: Theme.textSecondary
                    font.pixelSize: Theme.sizeLg
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                }
            }
            HubButton {
                anchors.right: parent.right
                y: 8
                implicitWidth: 24; implicitHeight: 24
                icon: "check"; iconSize: 15
                label: qsTr("Dismiss %1").arg(row.modelData.summary || "")
                onClicked: NotificationService.dismiss(row.modelData.id)
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.hairline }
        }
    }
    Item { width: 1; height: 8 }
    HubButton {
        icon: "right"; iconSize: 14
        text: qsTr("Open event history")
        pixelSize: Theme.sizeLg
        LayoutMirroring.enabled: true
        LayoutMirroring.childrenInherit: true
        onClicked: ev.host.jump("notifications")
    }
}
