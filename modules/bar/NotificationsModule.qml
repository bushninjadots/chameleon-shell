import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// NotificationsModule — bell LineIcon + unread badge inside a 24px tonal well.
// Left-click toggles NotificationsDrawer; right-click toggles DND.
Module {
    id: root

    readonly property int count: NotificationService.unreadCount
    readonly property bool dnd: NotificationService.dnd
    readonly property string badgeText: String(Math.min(99, count))

    implicitWidth: well.implicitWidth
    implicitHeight: 24

    Rectangle {
        id: well
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: row.implicitWidth + 16
        height: 24
        radius: root.wellRadius
        color: mouse.containsMouse || Ui.notificationsOpen ? Theme.elevated : Theme.surface
        border.width: 1
        border.color: Ui.notificationsOpen ? Theme.signal : Theme.hairline
        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 5

            LineIcon {
                name: "bell"
                width: 13; height: 13
                anchors.verticalCenter: parent.verticalCenter
                color: root.dnd ? Theme.muted : (root.count > 0 ? Theme.text : Theme.textSecondary)
            }

            Rectangle {
                visible: !root.dnd && root.count > 0
                width: Math.max(16, countLbl.implicitWidth + 8)
                height: 15
                radius: root.barCh > 0 ? 0 : 7.5
                color: root.accentColor
                anchors.verticalCenter: parent.verticalCenter

                BarLabel {
                    id: countLbl
                    anchors.centerIn: parent
                    text: root.badgeText
                    ignoreTextOverride: true
                    baseColor: Theme.base
                    font.pixelSize: Theme.sizeSm
                    strong: true
                }
            }

            BarLabel {
                visible: root.dnd && root.density !== "icon"
                text: "DND"
                baseColor: Theme.muted
                font.pixelSize: Theme.sizeSm
                font.strikeout: true
                strong: true
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (e) => {
            if (e.button === Qt.RightButton) {
                NotificationService.setDnd(!NotificationService.dnd)
            } else {
                if (root.bar) {
                    root.bar.drawerOpen = false
                    root.bar.bentoView = ""
                }
                Ui.notificationsOpen = !Ui.notificationsOpen
            }
        }
    }
}
