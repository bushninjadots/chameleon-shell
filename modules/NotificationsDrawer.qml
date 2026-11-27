pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// NotificationsDrawer — floating live toast stack (WlrLayer.Overlay) + slide-out history drawer.
// Reuses HudFrame, HazardBar, TacticalToggle, and Theme tokens exclusively (zero hardcoded hex).
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"
    readonly property real topClearance: {
        const b = ShellState.bar("top")
        const h = b.height || 30
        const g = (b.shape === "full") ? 0 : (b.gapsOut !== undefined ? b.gapsOut : 6)
        const nd = (b.shape === "notch" && b.notches)
                 ? b.notches.reduce((m, n) => Math.max(m, n.depth || 0), 0) : 0
        return Math.round(h + g + nd + 8)
    }

    // Group active notifications by appName (preserving newest-app-first order)
    readonly property var appGroups: {
        const list = NotificationService.activeNotifications || []
        const order = []
        const map = {}
        for (let i = 0; i < list.length; i++) {
            const n = list[i]
            const key = n.appName || "SYSTEM"
            if (!map[key]) {
                map[key] = { appName: key, items: [] }
                order.push(map[key])
            }
            map[key].items.push(n)
        }
        return order
    }

    component Label: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold
        font.letterSpacing: 0.5
    }

    // ── 1. Floating Live Toast Stack (top-right WlrLayer.Overlay, hidden when DND or drawer open) ───
    PanelWindow {
        id: toastWin
        visible: !NotificationService.dnd && !Ui.notificationsOpen && NotificationService.activeToasts.length > 0
        screen: root.screenNow
        anchors { top: true; right: true }
        margins { top: root.topClearance; right: 14 }
        implicitWidth: 320
        implicitHeight: Math.max(1, toastCol.implicitHeight + 8)
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-toasts"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: NotificationService.activeToasts.some(t => t.hasInlineReply) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        Column {
            id: toastCol
            width: parent.width
            spacing: 8

            Repeater {
                model: NotificationService.activeToasts

                HudFrame {
                    id: toastCard
                    required property var modelData
                    readonly property bool isCritical: modelData.urgency === "critical"
                    readonly property int durationMs: isCritical ? 8000 : 5000
                    property real remainingMs: durationMs
                    property bool hovered: hoverArea.containsMouse

                    width: toastCol.width
                    tagText: "SYS.ALERT // " + modelData.appName.toUpperCase()
                    frameStyle: isCritical ? "cockpit" : (root.cockpit ? "cockpit" : "hairline")
                    isAlert: isCritical
                    showFooter: false

                    Timer {
                        interval: 50
                        repeat: true
                        running: toastWin.visible && !toastCard.hovered && !replyInput.activeFocus
                        onTriggered: {
                            toastCard.remainingMs -= 50
                            if (toastCard.remainingMs <= 0) {
                                NotificationService.dismissToast(toastCard.modelData.id)
                            }
                        }
                    }

                    Item {
                        width: toastCard.width - toastCard.padding * 2
                        height: bodyCol.implicitHeight

                        MouseArea {
                            id: hoverArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NotificationService.dismissToast(toastCard.modelData.id)
                        }

                        ColumnLayout {
                            id: bodyCol
                            width: parent.width
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Label {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: toastCard.modelData.summary || toastCard.modelData.appName
                                    color: toastCard.isCritical ? Theme.warning : Theme.text
                                    font.pixelSize: Theme.sizeMd
                                }

                                Label {
                                    text: "✕"
                                    color: Theme.muted
                                    font.pixelSize: Theme.sizeXs
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: NotificationService.dismiss(toastCard.modelData.id)
                                    }
                                }
                            }

                            Text {
                                visible: toastCard.modelData.body.length > 0
                                Layout.fillWidth: true
                                text: toastCard.modelData.body
                                color: Theme.textSecondary
                                font.family: Theme.font
                                font.features: Theme.fontFeatures
                                font.pixelSize: Theme.sizeSm
                                wrapMode: Text.Wrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                            }

                            // Clickable notification action buttons
                            Flow {
                                visible: (toastCard.modelData.actions || []).length > 0
                                Layout.fillWidth: true
                                spacing: 4

                                Repeater {
                                    model: toastCard.modelData.actions || []
                                    Rectangle {
                                        id: actBtn
                                        required property var modelData
                                        width: actLbl.implicitWidth + 12
                                        height: 18
                                        color: actMouse.containsMouse ? Theme.signal : Theme.base
                                        border.width: 1
                                        border.color: actMouse.containsMouse ? Theme.signal : Theme.hairline

                                        Label {
                                            id: actLbl
                                            anchors.centerIn: parent
                                            text: actBtn.modelData.label.toUpperCase()
                                            color: actMouse.containsMouse ? Theme.base : Theme.text
                                            font.pixelSize: Theme.sizeXs
                                        }

                                        MouseArea {
                                            id: actMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: NotificationService.invokeAction(toastCard.modelData.id, actBtn.modelData.id)
                                        }
                                    }
                                }
                            }

                            // Inline reply input (when app supports freedesktop inline-reply)
                            Rectangle {
                                visible: toastCard.modelData.hasInlineReply === true
                                Layout.fillWidth: true
                                implicitHeight: 22
                                color: Theme.base
                                border.width: 1
                                border.color: replyInput.activeFocus ? Theme.signal : Theme.hairline

                                TextInput {
                                    id: replyInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    verticalAlignment: Text.AlignVCenter
                                    color: Theme.text
                                    selectionColor: Theme.signal
                                    selectedTextColor: Theme.base
                                    font.family: Theme.font
                                    font.pixelSize: Theme.sizeXs
                                    clip: true
                                    Keys.onReturnPressed: {
                                        if (text.trim().length > 0) {
                                            NotificationService.sendInlineReply(toastCard.modelData.id, text)
                                            text = ""
                                        }
                                    }

                                    Text {
                                        visible: replyInput.text.length === 0
                                        text: toastCard.modelData.inlineReplyPlaceholder || "REPLY..."
                                        color: Theme.muted
                                        font.family: Theme.font
                                        font.pixelSize: Theme.sizeXs
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }

                            // 1px countdown decay bar (pauses on hover)
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 1
                                color: Theme.elevated

                                Rectangle {
                                    width: Math.max(0, Math.round(parent.width * (toastCard.remainingMs / toastCard.durationMs)))
                                    height: 1
                                    color: toastCard.isCritical ? Theme.warning : Theme.signal
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── 2. Slide-Out Notification History Drawer (toggled by NotificationsModule) ───────────────────
    PanelWindow {
        id: drawerWin
        visible: Ui.notificationsOpen
        screen: root.screenNow
        anchors { top: true; right: true; bottom: true }
        margins { top: root.topClearance; right: 14; bottom: 16 }
        implicitWidth: 360
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-notifications"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        HyprlandFocusGrab {
            windows: [drawerWin]
            active: drawerWin.visible
            onCleared: Ui.notificationsOpen = false
        }

        HudFrame {
            id: drawerFrame
            width: parent.width
            height: Math.min(parent.height, Math.max(150, drawerCol.implicitHeight + padding * 2 + headerH + 8))
            tagText: "NTF.LOG // NOTIFICATIONS"
            frameStyle: root.cockpit ? "cockpit" : "hairline"
            showFooter: false
            focus: true
            Keys.onEscapePressed: Ui.notificationsOpen = false

            Item {
                width: drawerFrame.width - drawerFrame.padding * 2
                height: drawerFrame.height - drawerFrame.headerH - drawerFrame.padding * 2

                ColumnLayout {
                    id: drawerCol
                    anchors.fill: parent
                    spacing: 7

                    // Top controls: DND toggle + CLEAR ALL + Close
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        TacticalToggle {
                            label: "DND"
                            checked: NotificationService.dnd
                            onToggled: (on) => NotificationService.setDnd(on)
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            implicitWidth: 70
                            implicitHeight: 22
                            color: clearMouse.containsMouse ? Theme.surface : Theme.base
                            border.width: 1
                            border.color: NotificationService.unreadCount > 0 ? Theme.hairline : Theme.elevated

                            Label {
                                anchors.centerIn: parent
                                text: "CLEAR ALL"
                                color: NotificationService.unreadCount > 0 ? Theme.text : Theme.muted
                                font.pixelSize: Theme.sizeXs
                            }

                            MouseArea {
                                id: clearMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: NotificationService.unreadCount > 0
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: NotificationService.dismissAll()
                            }
                        }

                        Rectangle {
                            implicitWidth: 22
                            implicitHeight: 22
                            color: closeMouse.containsMouse ? Theme.surface : Theme.base
                            border.width: 1
                            border.color: Theme.hairline

                            Label { anchors.centerIn: parent; text: "✕"; color: Theme.muted; font.pixelSize: Theme.sizeXs }

                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Ui.notificationsOpen = false
                            }
                        }
                    }

                    // DND amber notice bar if DND is active
                    Rectangle {
                        visible: NotificationService.dnd
                        Layout.fillWidth: true
                        implicitHeight: 20
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.hairline

                        HazardBar {
                            x: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 34; height: 6
                            variant: "signal"
                            intensity: 0.7
                        }

                        Label {
                            x: 46
                            anchors.verticalCenter: parent.verticalCenter
                            text: "DO NOT DISTURB // POPUPS SUPPRESSED"
                            color: Theme.muted
                            font.pixelSize: Theme.sizeXs
                        }
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

                    // Empty state
                    Item {
                        visible: root.appGroups.length === 0
                        Layout.fillWidth: true
                        implicitHeight: 72

                        Label {
                            anchors.centerIn: parent
                            text: "NO NOTIFICATIONS // ALL CLEAR"
                            color: Theme.muted
                            font.pixelSize: Theme.sizeXs
                            font.weight: Font.Medium
                        }
                    }

                    // App-grouped notification cards
                    Flickable {
                        visible: root.appGroups.length > 0
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.maximumHeight: Math.max(120, drawerWin.height - 100)
                        implicitHeight: Math.min(440, groupsCol.implicitHeight)
                        contentHeight: groupsCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: groupsCol
                            width: parent.width
                            spacing: 8

                            Repeater {
                                model: root.appGroups

                                Column {
                                    id: appGroup
                                    required property var modelData
                                    width: groupsCol.width
                                    spacing: 3

                                    // App group header
                                    RowLayout {
                                        width: parent.width
                                        Label {
                                            text: appGroup.modelData.appName.toUpperCase()
                                            color: Theme.signal
                                            font.pixelSize: Theme.sizeXs
                                        }
                                        Item { Layout.fillWidth: true }
                                        Label {
                                            text: appGroup.modelData.items.length + " MSG"
                                            color: Theme.muted
                                            font.pixelSize: Theme.sizeXs
                                            font.weight: Font.Medium
                                        }
                                    }

                                    Repeater {
                                        model: appGroup.modelData.items

                                        Rectangle {
                                            id: histCard
                                            required property var modelData
                                            readonly property bool isCritical: modelData.urgency === "critical"
                                            width: appGroup.width
                                            height: cardCol.implicitHeight + 10
                                            color: cardMouse.containsMouse ? Theme.surface : Theme.base
                                            border.width: 1
                                            border.color: isCritical ? Theme.warning : Theme.hairline

                                            // Left urgency stripe (2px)
                                            Rectangle {
                                                x: 0; y: 0; width: 2; height: parent.height
                                                color: histCard.isCritical ? Theme.warning
                                                     : (histCard.modelData.urgency === "low" ? Theme.hairline : Theme.signal)
                                            }

                                            MouseArea {
                                                id: cardMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: NotificationService.dismiss(histCard.modelData.id)
                                            }

                                            ColumnLayout {
                                                id: cardCol
                                                x: 8; y: 5
                                                width: parent.width - 14
                                                spacing: 2

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 6

                                                    Label {
                                                        Layout.fillWidth: true
                                                        elide: Text.ElideRight
                                                        text: (histCard.isCritical ? "[!] " : "") + (histCard.modelData.summary || histCard.modelData.appName)
                                                        color: histCard.isCritical ? Theme.warning : Theme.text
                                                        font.pixelSize: Theme.sizeSm
                                                    }

                                                    Label {
                                                        text: NotificationService.formatTime(histCard.modelData.timestamp)
                                                        color: Theme.muted
                                                        font.pixelSize: Theme.sizeXs
                                                        font.weight: Font.Medium
                                                    }
                                                }

                                                Text {
                                                    visible: histCard.modelData.body.length > 0
                                                    Layout.fillWidth: true
                                                    text: histCard.modelData.body
                                                    color: Theme.textSecondary
                                                    font.family: Theme.font
                                                    font.features: Theme.fontFeatures
                                                    font.pixelSize: Theme.sizeXs
                                                    wrapMode: Text.Wrap
                                                    maximumLineCount: 3
                                                    elide: Text.ElideRight
                                                }

                                                Flow {
                                                    visible: (histCard.modelData.actions || []).length > 0
                                                    Layout.fillWidth: true
                                                    spacing: 4

                                                    Repeater {
                                                        model: histCard.modelData.actions || []
                                                        Rectangle {
                                                            id: hAct
                                                            required property var modelData
                                                            width: hActLbl.implicitWidth + 10
                                                            height: 16
                                                            color: hActMouse.containsMouse ? Theme.signal : Theme.surface
                                                            border.width: 1
                                                            border.color: Theme.hairline

                                                            Label {
                                                                id: hActLbl
                                                                anchors.centerIn: parent
                                                                text: hAct.modelData.label.toUpperCase()
                                                                color: hActMouse.containsMouse ? Theme.base : Theme.text
                                                                font.pixelSize: Theme.sizeXs
                                                            }

                                                            MouseArea {
                                                                id: hActMouse
                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: NotificationService.invokeAction(histCard.modelData.id, hAct.modelData.id)
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
