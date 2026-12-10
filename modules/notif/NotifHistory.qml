pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

PanelWindow {
    required property var drawer
    id: drawerWin
    // the Faultline bar brings its own drawer (modules/daybreak) on the same Ui.notificationsOpen flag
    visible: Ui.notificationsOpen          // the one notification drawer on every bar and skin (Daybreak rail removed)
    screen: drawerWin.drawer.screenNow
    anchors { top: true; right: true; bottom: true }
    margins { top: drawerWin.drawer.topClearance; right: 14; bottom: ShellState.bottomBarReservedHeight + 14 + Ui.petLift(drawerWin.drawer.screenNow) }
    implicitWidth: 360
    exclusiveZone: 0
    exclusionMode: ExclusionMode.Ignore   // the margins already clear the bars; Normal made Hyprland add them twice
    color: "transparent"
    WlrLayershell.namespace: "chameleon-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    HyprlandFocusGrab {
        windows: [drawerWin]
        active: drawerWin.visible
        onCleared: { Ui.notificationsGrabClosedAt = Date.now(); Ui.notificationsOpen = false }   // the bell's own click lands here first
    }

    HudFrame {
        id: drawerFrame
        width: parent.width
        height: Math.min(parent.height, Math.max(150, drawerCol.implicitHeight + padding * 2 + headerH + 8))
        tagText: "NTF.LOG // NOTIFICATIONS"
        frameStyle: drawerWin.drawer.cockpit ? "cockpit" : "hairline"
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
                    spacing: Theme.spaceSm

                    TacticalToggle { settingsRow: true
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

                        NotifLabel {
                            anchors.centerIn: parent
                            text: "CLEAR ALL"
                            color: NotificationService.unreadCount > 0 ? Theme.text : Theme.textSecondary
                            font.pixelSize: Theme.sizeXs
                        }

                        PanelAction {
                            label: qsTr("Clear notifications")
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: NotificationService.unreadCount > 0
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onActivated: NotificationService.dismissAll()
                        }
                    }

                    Rectangle {
                        implicitWidth: 22
                        implicitHeight: 22
                        color: closeMouse.containsMouse ? Theme.surface : Theme.base
                        border.width: 1
                        border.color: Theme.hairline

                        NotifLabel { anchors.centerIn: parent; text: "✕"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }

                        PanelAction {
                            label: qsTr("Close notification history")
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onActivated: Ui.notificationsOpen = false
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

                    NotifLabel {
                        x: 46
                        anchors.verticalCenter: parent.verticalCenter
                        text: "DO NOT DISTURB // POPUPS SUPPRESSED"
                        color: Theme.muted
                        font.pixelSize: Theme.sizeXs
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }

                // Empty state
                Item {
                    visible: drawerWin.drawer.appGroups.length === 0
                    Layout.fillWidth: true
                    implicitHeight: 72

                    NotifLabel {
                        anchors.centerIn: parent
                        text: "NO NOTIFICATIONS // ALL CLEAR"
                        color: Theme.muted
                        font.pixelSize: Theme.sizeXs
                        font.weight: Font.Medium
                    }
                }

                // App-grouped notification cards
                Flickable {
                    id: groupsFlick
                    visible: drawerWin.drawer.appGroups.length > 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.maximumHeight: Math.max(120, drawerWin.height - 100)
                    implicitHeight: Math.min(440, groupsCol.implicitHeight)
                    contentHeight: groupsCol.implicitHeight
                    clip: true
                    activeFocusOnTab: visible
                    Keys.onUpPressed: contentY = Math.max(0, contentY - 48)
                    Keys.onDownPressed: contentY = Math.min(Math.max(0, contentHeight - height), contentY + 48)
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_PageUp) { contentY = Math.max(0, contentY - height * 0.8); event.accepted = true }
                        else if (event.key === Qt.Key_PageDown) { contentY = Math.min(Math.max(0, contentHeight - height), contentY + height * 0.8); event.accepted = true }
                    }
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: groupsCol
                        width: parent.width
                        spacing: Theme.spaceMd

                        Repeater {
                            model: drawerWin.drawer.appGroups

                            Column {
                                id: appGroup
                                required property var modelData
                                width: groupsCol.width
                                spacing: 3

                                // App group header
                                RowLayout {
                                    width: parent.width
                                    NotifLabel {
                                        text: appGroup.modelData.appName.toUpperCase()
                                        color: Theme.signalInk
                                        font.pixelSize: Theme.sizeXs
                                    }
                                    Item { Layout.fillWidth: true }
                                    NotifLabel {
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

                                        PanelAction {
                                            label: qsTr("Dismiss notification")
                                            id: cardMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onActivated: NotificationService.dismiss(histCard.modelData.id)
                                        }

                                        ColumnLayout {
                                            id: cardCol
                                            x: 8; y: 5
                                            width: parent.width - 14
                                            spacing: Theme.spaceXxs

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: Theme.spaceSm

                                                NotifLabel {
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideRight
                                                    text: (histCard.isCritical ? "[!] " : "") + (histCard.modelData.summary || histCard.modelData.appName)
                                                    color: histCard.isCritical ? Theme.warningInk : Theme.text
                                                    font.pixelSize: Theme.sizeSm
                                                }

                                                NotifLabel {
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
                                                spacing: Theme.spaceXs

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

                                                        NotifLabel {
                                                            id: hActLbl
                                                            anchors.centerIn: parent
                                                            text: hAct.modelData.label.toUpperCase()
                                                            color: hActMouse.containsMouse ? Theme.base : Theme.text
                                                            font.pixelSize: Theme.sizeXs
                                                        }

                                                        PanelAction {
                                                            label: qsTr("Run notification action")
                                                            id: hActMouse
                                                            anchors.fill: parent
                                                            anchors.topMargin: -4
                                                            anchors.bottomMargin: -4
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onActivated: NotificationService.invokeAction(histCard.modelData.id, hAct.modelData.id)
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
