import QtQuick
import qs.services
import qs.components
import qs.modules.bar
import qs.modules.island

// NotificationsModule — bell LineIcon + unread badge inside BarWell. Right-click toggles DND.
Module {
    id: root

    readonly property int count: NotificationService.unreadCount
    readonly property bool dnd: NotificationService.dnd
    readonly property string badgeText: String(Math.min(99, count))

    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: root.dnd ? "Notifications, Do Not Disturb" : ("Notifications, " + root.count + " unread")
    Accessible.onPressAction: root.toggleDrawer()
    Keys.onSpacePressed: root.toggleDrawer()
    Keys.onReturnPressed: root.toggleDrawer()

    tip: root.dnd ? qsTr("Do Not Disturb is on · right-click to turn it off")
        : (root.count === 0 ? qsTr("No new notifications") : root.count === 1 ? qsTr("1 new notification") : qsTr("%1 new notifications").arg(root.count)) + qsTr(" · right-click for Do Not Disturb")

    // with Inkline on, the bell opens the bar's own messages page; the drawer stays for its shortcut
    readonly property bool paged: Boolean(root.bar && root.bar.popouts && root.bar.ink && root.bar.ink.on)
    IslandPopupHost { id: host; module: root; pageKey: root.paged ? "notifications" : ""; popup: "" }

    function toggleDrawer() {
        if (root.paged) { host.toggle(); return }
        if (root.bar) root.bar.bentoView = ""
        // a click on the bell while the drawer is open first clears the drawer's focus grab (closing it):
        // that same click must not open it again
        if (!Ui.notificationsOpen && Date.now() - Ui.notificationsGrabClosedAt < 400) return
        if (!Ui.notificationsOpen) Ui.notificationsFrom = root.place()
        Ui.notificationsOpen = !Ui.notificationsOpen
    }
    // where on the screen this bell is: the list opens next to it
    function place() {
        if (!root.bar) return null
        const p = root.mapToItem(null, root.width / 2, root.height / 2)
        if (root.bar.vertical) return { side: root.bar.isRight ? "right" : "left", at: p.y, clear: root.bar.edgeAt ? root.bar.edgeAt(root.section) : 0 }
        return { side: root.bar.isBottom ? "bottom" : "top", at: (root.bar.screenOriginX || 0) + p.x, clear: 0 }
    }

    BarWell {
        id: well
        mod: root
        active: Ui.notificationsOpen || root.paged && host.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical || root.cell ? 1 : (root.dnd ? root.density !== "icon" : root.count > 0) ? 2 : 1   // Grid still spaces out hidden columns
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            LineIcon {
                name: root.dnd ? "bellOff" : "bell"
                width: 13; height: 13
                color: root.dnd ? Theme.textSecondary : (root.count > 0 ? Theme.text : Theme.textSecondary)
            }
            Rectangle {
                visible: !root.dnd && root.count > 0 && !root.cell
                width: Math.max(16, countLbl.implicitWidth + 8)
                height: 15
                radius: root.barCh > 0 ? 0 : 7.5
                color: root.accentColor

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
                text: root.vertical ? "DND" : root.word("Quiet", "DND")
                baseColor: Theme.textSecondary
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
        }
    }

    Rectangle {       // in a corner's small button the number is a dot on the bell
        visible: root.cell !== null && !root.dnd && root.count > 0
        x: Math.round(well.width / 2) + 4; y: Math.round(well.height / 2) - 9; width: 7; height: 7; radius: width / 2
        color: root.accentColor
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (e) => {
            if (e.button === Qt.RightButton) NotificationService.setDnd(!NotificationService.dnd)
            else root.toggleDrawer()
        }
    }
}
