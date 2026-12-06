pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.daybreak

// DaybreakInboxContent — the Faultline event rail (sandbox .day-inbox): a full-height edge rail that slides in, a plain
// item so DaybreakInbox's window hosts it and the check tool mounts it offscreen. (The Daybreak paper-card variant was
// removed with the pen trim; the module keeps its daybreak/ name because Faultline grew out of it.)
// edge = the bar's edge: a left bar puts the panel on the left and slides it in from there, any other on the right.
// History, All/Unread filter, mark read, clear all — over NotificationService's live history, read flags in DaybreakState.
FocusScope {
    id: root

    property bool open: false
    property real t: root.open ? 1 : 0
    property string filter: "all"
    property string edge: "top"
    readonly property bool leftSide: root.edge === "left"
    readonly property bool fromBottom: root.edge === "bottom"

    readonly property real panelW: Math.min(root.width, 520)
    readonly property real padX: 23
    readonly property Item panelHit: panel
    readonly property var entries: DaybreakState.entries
    readonly property var shown: {
        const ids = DaybreakState.readIds
        return root.filter === "unread" ? root.entries.filter(e => ids[String(e.id)] !== true) : root.entries
    }
    readonly property real chromeH: header.height + tools.height + footer.height
    readonly property real listH: root.shown.length > 0 ? list.contentHeight : empty.implicitHeight

    Keys.onEscapePressed: DaybreakState.closeInbox()
    onOpenChanged: if (root.open) closeBtn.forceActiveFocus()

    Rectangle {
        id: panel
        x: root.leftSide ? 0 : root.width - width
        y: 0
        width: root.panelW
        height: root.height
        color: Theme.base
        radius: 0
        border.width: 0
        border.color: Theme.hairline
        opacity: 1
        Accessible.role: Accessible.Pane
        Accessible.name: "Notifications"
        transform: Translate {
            x: (root.leftSide ? -1 : 1) * (panel.width + 4) * (1 - root.t)
            y: 0
        }

        // header: a bare display title
        Rectangle {
            id: header
            width: parent.width
            height: 28 + title.height + 18
            color: "transparent"
            topLeftRadius: panel.radius
            topRightRadius: panel.radius
            Text {
                id: title
                x: 22
                y: 28
                width: header.width - x - closeBtn.width - root.padX - 8
                text: "NOTIFICATIONS"
                color: Theme.text
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.sizeXl * 3.5      // sandbox 74 px display
                font.weight: Font.Bold
                font.letterSpacing: -1.5
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: Theme.sizeXl
                lineHeight: 0.9
            }
            DaybreakButton {
                id: closeBtn
                anchors.right: parent.right
                anchors.rightMargin: root.padX - 7
                anchors.verticalCenter: title.verticalCenter
                height: 34
                icon: "close"
                iconSize: 17
                square: true
                ink: Theme.text
                accessibleName: "Close notifications"
                onActivated: DaybreakState.closeInbox()
            }
        }

        // tools: All / Unread filter + mark all read
        Item {
            id: tools
            y: header.height
            width: parent.width
            height: 56
            Row {
                x: root.padX - 7
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Accessible.role: Accessible.PageTabList
                Accessible.name: "Filter notifications"
                Repeater {
                    model: [{ key: "all", label: "All" }, { key: "unread", label: "Unread" }]
                    DaybreakButton {
                        id: chip
                        required property var modelData
                        height: 32
                        minW: 0
                        padX: 9
                        square: true
                        label: chip.modelData.label
                        labelFamily: Theme.fontMono
                        active: root.filter === chip.modelData.key
                        activeFill: Theme.signal
                        activeInk: Theme.base
                        accessibleName: "Show " + chip.modelData.label.toLowerCase() + (chip.active ? ", selected" : "")
                        onActivated: root.filter = chip.modelData.key
                    }
                }
            }
            DaybreakButton {
                anchors.right: parent.right
                anchors.rightMargin: root.padX - 7
                anchors.verticalCenter: parent.verticalCenter
                height: 32
                minW: 0
                square: true
                label: "Mark all read"
                labelFamily: Theme.fontMono
                enabled: DaybreakState.unread > 0
                onActivated: DaybreakState.markAllRead()
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.hairline }
        }

        ListView {
            id: list
            x: 22
            y: header.height + tools.height
            width: panel.width - x * 2
            height: Math.max(0, panel.height - root.chromeH)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.shown
            visible: root.shown.length > 0
            Accessible.role: Accessible.List
            Accessible.name: "Notification history"
            delegate: DaybreakEntry {
                host: root
                width: list.width
            }
        }

        Column {
            id: empty
            visible: root.shown.length === 0
            y: header.height + tools.height + 40
            width: parent.width
            spacing: 9
            DaybreakIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 28; name: "bell"; color: Theme.textSecondary }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.filter === "unread" ? "No unread notifications" : "No notifications yet"
                color: Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeLg
            }
            Item { width: 1; height: 40 - parent.spacing }
        }

        Item {
            id: footer
            y: panel.height - height
            width: parent.width
            height: 56
            Rectangle { width: parent.width; height: 1; color: Theme.hairline }
            DaybreakButton {
                anchors.right: parent.right
                anchors.rightMargin: root.padX - 7
                anchors.verticalCenter: parent.verticalCenter
                height: 32
                minW: 0
                square: true
                label: "Clear all"
                labelFamily: Theme.fontMono
                ink: Theme.textSecondary
                enabled: root.entries.length > 0
                onActivated: DaybreakState.clearAll()
            }
        }

        // the rail's lit edge (sandbox border-left: 2px accent)
        Rectangle { x: root.leftSide ? parent.width - 2 : 0; width: 2; height: parent.height; color: Theme.signal }
    }
}
