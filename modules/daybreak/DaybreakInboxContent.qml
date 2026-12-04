pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.daybreak

// DaybreakInboxContent — the Daybreak notification drawer / Faultline event rail (sandbox .day-inbox), a plain item so
// DaybreakInbox's window hosts it and the check tool mounts it offscreen. rail = layout.skin "faultline": a full-height
// edge rail that slides in; otherwise a floating paper card that drops in under a top bar (rises over a bottom one).
// edge = the bar's edge: a left bar puts the panel on the left and slides it in from there, any other on the right.
// History, All/Unread filter, mark read, clear all — over NotificationService's live history, read flags in DaybreakState.
FocusScope {
    id: root

    property bool rail: (ShellState.layout || {}).skin === "faultline"
    property bool open: false
    property real t: root.open ? 1 : 0
    property string filter: "all"
    property string edge: "top"
    readonly property bool leftSide: root.edge === "left"
    readonly property bool fromBottom: root.edge === "bottom"

    readonly property real panelW: Math.min(root.width, root.rail ? 520 : 410)
    readonly property real padX: root.rail ? 23 : 18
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
        y: root.rail || !root.fromBottom ? 0 : root.height - height
        width: root.panelW
        height: root.rail ? root.height : Math.min(root.height, root.chromeH + root.listH)
        color: root.rail ? Theme.base : Theme.surface
        radius: root.rail ? 0 : 10
        border.width: root.rail ? 0 : 1
        border.color: Theme.hairline
        opacity: root.rail ? 1 : root.t
        Accessible.role: Accessible.Pane
        Accessible.name: "Notifications"
        transform: Translate {
            x: root.rail ? (root.leftSide ? -1 : 1) * (panel.width + 4) * (1 - root.t) : 0
            y: root.rail ? 0 : (root.fromBottom ? 10 : -10) * (1 - root.t)
        }

        // header: inverse ink band on the card, a bare display title on the rail
        Rectangle {
            id: header
            width: parent.width
            height: root.rail ? 28 + title.height + 18 : 24 + Math.max(title.height, 32)
            color: root.rail ? "transparent" : Theme.text
            topLeftRadius: panel.radius
            topRightRadius: panel.radius
            Text {
                id: title
                x: root.rail ? 22 : root.padX
                y: root.rail ? 28 : (header.height - height) / 2
                width: header.width - x - closeBtn.width - root.padX - 8
                text: root.rail ? "NOTIFICATIONS" : "Notifications"
                color: root.rail ? Theme.text : Theme.base
                font.family: Theme.fontDisplay
                font.pixelSize: root.rail ? Theme.sizeXl * 3.5 : Theme.sizeXl * 2      // sandbox 74 / 37 px display
                font.weight: root.rail ? Font.Bold : Font.Normal
                font.letterSpacing: root.rail ? -1.5 : -0.8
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
                square: root.rail
                ink: root.rail ? Theme.text : Theme.base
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
                        square: root.rail
                        label: chip.modelData.label
                        labelFamily: root.rail ? Theme.fontMono : Theme.font
                        active: root.filter === chip.modelData.key
                        activeFill: root.rail ? Theme.signal : Theme.elevated
                        activeInk: root.rail ? Theme.base : Theme.signal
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
                square: root.rail
                label: "Mark all read"
                labelFamily: root.rail ? Theme.fontMono : Theme.font
                enabled: DaybreakState.unread > 0
                onActivated: DaybreakState.markAllRead()
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.hairline }
        }

        ListView {
            id: list
            x: root.rail ? 22 : 0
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
                font.family: root.rail ? Theme.fontMono : Theme.font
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
                square: root.rail
                label: "Clear all"
                labelFamily: root.rail ? Theme.fontMono : Theme.font
                ink: Theme.textSecondary
                enabled: root.entries.length > 0
                onActivated: DaybreakState.clearAll()
            }
        }

        // the rail's lit edge (sandbox border-left: 2px accent)
        Rectangle { visible: root.rail; x: root.leftSide ? parent.width - 2 : 0; width: 2; height: parent.height; color: Theme.text }
    }
}
