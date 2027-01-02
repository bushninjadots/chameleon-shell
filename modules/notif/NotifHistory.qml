pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.bento
import "NotifPlace.js" as Place

PanelWindow {
    required property var drawer
    id: drawerWin
    visible: Ui.notificationsOpen
    screen: drawerWin.drawer.screenNow
    anchors { top: true; right: true; bottom: true }
    margins { top: drawerWin.drawer.topClearance - room; right: Place.right(Ui.notificationsFrom, screen ? screen.width : 1920, Ui.panelInset) - room; bottom: ShellState.bottomBarReservedHeight + 14 + Ui.petLift(drawerWin.drawer.screenNow) - room }
    readonly property real room: Shadows.room      // around the panel, for its shadow
    implicitWidth: 376 + 2 * room
    exclusiveZone: 0
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    // input only on the visible frame: the transparent area below a short drawer passes clicks through
    mask: Region { item: drawerFrame }
    WlrLayershell.namespace: "chameleon-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    HyprlandFocusGrab {
        windows: [drawerWin]
        active: drawerWin.visible
        onCleared: { Ui.notificationsGrabClosedAt = Date.now(); Ui.notificationsOpen = false }
    }

    PanelShadows { part: "notes" }
    AdaptiveContainer {
        id: drawerFrame; casts: true
        x: drawerWin.room; y: Place.y(Ui.notificationsFrom, drawerWin.drawer.topClearance, drawerWin.room, parent.height, height)
        width: 376
        height: Math.min(parent.height - 2 * drawerWin.room, Math.max(180, drawerCol.implicitHeight + 24))
        barId: "top"
        radius: Theme.corner(10)
        panelOpacity: inh("opacity", Hypr.blurEnabled ? 0.82 : 0.92)
        fillMode: inh("fill", Hypr.blurEnabled ? "glass" : "solid") === "none" ? "glass" : inh("fill", Hypr.blurEnabled ? "glass" : "solid")
        focus: true
        Keys.onEscapePressed: Ui.notificationsOpen = false

        PointerInkLayer { id: ptrInk; anchors.fill: parent; z: 55; active: drawerWin.visible }
        BentoInkBackdrop {
            id: inkBg
            opacity: 0.22
            clip: true
            edgeMarks: drawerFrame.borderMode !== "none"
            useExternalPointer: true
            extMousePos: ptrInk.pointerPos
            extMouseStrength: ptrInk.pointerStrength
            anchors.fill: parent
            anchors.margins: 2
            shown: drawerWin.visible; showAmbientOrb: false   // the ring crossed the text
            cornerRadius: Theme.corner(10)
        }

        ColumnLayout {
            id: drawerCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Item {
                    Layout.preferredWidth: 13; Layout.preferredHeight: 13
                    LineIcon {
                        anchors.centerIn: parent; name: "bell"; width: 13; height: 13
                        color: NotificationService.dnd ? Theme.muted : Theme.prismPrimary
                    }
                }
                NotifLabel {
                    text: qsTr("Notifications")
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.sizeTitle
                    font.weight: Font.Bold
                    color: Theme.text
                }
                Rectangle {
                    visible: NotificationService.unreadCount > 0
                    radius: Theme.corner(4); color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
                    border.width: 1; border.color: Theme.signal
                    implicitWidth: cntLbl.implicitWidth + 8; implicitHeight: 16
                    NotifLabel { id: cntLbl; anchors.centerIn: parent; text: String(NotificationService.unreadCount); color: Theme.signalInk; font.pixelSize: Theme.sizeRead }
                }
                Item { Layout.fillWidth: true }
                BentoPillChip {
                    compact: true
                    text: qsTr("All activity")
                    label: qsTr("Open the activity history")
                    onActivated: { Ui.notificationsOpen = false; Ui.timelineOpen = true }
                }
                CloseButton { label: qsTr("Close notification history"); onActivated: Ui.notificationsOpen = false }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                TacticalToggle {
                    settingsRow: true
                    label: qsTr("Do not disturb")
                    checked: NotificationService.dnd
                    onToggled: (on) => NotificationService.setDnd(on)
                }
                Item { Layout.fillWidth: true }

                BentoPillChip {
                    compact: true
                    readonly property bool some: drawerWin.drawer.query !== "" || drawerWin.drawer.activeSource !== ""
                    text: some ? qsTr("Clear found") : qsTr("Clear all")
                    enabled: some ? drawerWin.drawer.foundIds.length > 0 : NotificationService.unreadCount > 0
                    label: some ? qsTr("Clear the notifications found") : qsTr("Clear notifications")
                    onActivated: { inkBg.kick(1); if (some) NotificationService.dismissSome(drawerWin.drawer.foundIds); else NotificationService.dismissAll() }
                }
            }

            NotifDndNote { Layout.fillWidth: true }

            NotifSearch {
                id: search
                Layout.fillWidth: true
                visible: NotificationService.unreadCount > 0
                shown: drawerWin.visible
                onAsked: words => drawerWin.drawer.query = words
                onScrolled: by => groupsFlick.nudge(by)
            }

            NotifAppFilter {
                Layout.fillWidth: true
                sources: drawerWin.drawer.sourceList
                totalCount: drawerWin.drawer.matchingCount
                activeKey: drawerWin.drawer.activeSource
                onPicked: key => drawerWin.drawer.activeSource = key
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 1; opacity: 0.65
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Theme.hairline }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            Item {
                visible: drawerWin.drawer.appGroups.length === 0
                Layout.fillWidth: true
                implicitHeight: 80

                NotifLabel {
                    anchors.centerIn: parent
                    text: (drawerWin.drawer.query || drawerWin.drawer.activeSource) ? qsTr("Nothing matches") : qsTr("No notifications")
                    color: Theme.muted
                    font.pixelSize: Theme.sizeRead
                    font.weight: Font.Medium
                }
            }

            Flickable {
                id: groupsFlick
                visible: drawerWin.drawer.appGroups.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.maximumHeight: Math.max(120, drawerWin.height - 140)
                implicitHeight: Math.min(440, groupsCol.implicitHeight)
                contentHeight: groupsCol.implicitHeight
                clip: true
                activeFocusOnTab: visible
                function nudge(by) { contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY + by)) }
                Keys.onUpPressed: nudge(-48)
                Keys.onDownPressed: nudge(48)
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_PageUp) { nudge(-height * 0.8); event.accepted = true }
                    else if (event.key === Qt.Key_PageDown) { nudge(height * 0.8); event.accepted = true }
                }
                boundsBehavior: Flickable.StopAtBounds
                Controls.ScrollBar.vertical: ChameleonScrollBar {}

                Column {
                    id: groupsCol
                    width: parent.width - (groupsFlick.contentHeight > groupsFlick.height ? 6 : 0)
                    spacing: 10

                    Repeater {
                        model: drawerWin.drawer.appGroups

                        Column {
                            id: appGroup
                            required property var modelData
                            width: groupsCol.width
                            spacing: 4

                            RowLayout {
                                width: parent.width
                                NotifLabel {
                                    text: appGroup.modelData.appName
                                    color: Theme.textSecondary   // a heading; signal is for focus and selection
                                    font.pixelSize: Theme.sizeRead
                                }
                                Item { Layout.fillWidth: true }
                                NotifLabel {
                                    text: String(appGroup.modelData.items.length)
                                    color: Theme.muted
                                    font.pixelSize: Theme.sizeRead
                                    font.weight: Font.Medium
                                }
                            }

                            Repeater {
                                model: appGroup.modelData.items

                                Rectangle {
                                    id: histCard
                                    required property var modelData
                                    readonly property bool isCritical: modelData.urgency === "critical"
                                    readonly property var buttons: (modelData.actions || []).filter(a => a.id !== "default")   // "default" is a click on the card
                                    width: appGroup.width
                                    height: cardCol.implicitHeight + 12
                                    radius: Theme.corner(7)
                                    clip: true
                                    color: cardMouse.containsMouse ? Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.82) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.74)
                                    border.width: 1
                                    border.color: isCritical ? Theme.warning : Theme.outline

                                    InkPointerReaction {
                                        z: 0; radius: Theme.corner(7)
                                        accent: histCard.isCritical ? Theme.warning : Theme.signal
                                        showRail: true
                                    }

                                    Rectangle {
                                        x: 3; y: 8; width: 2; height: parent.height - 16; radius: 1   // clear of the card's corners
                                        color: histCard.isCritical ? Theme.warning
                                             : (histCard.modelData.urgency === "low" ? Theme.hairline : Theme.signal)
                                    }

                                    PanelAction {
                                        label: qsTr("Open notification: %1").arg(histCard.modelData.summary || histCard.modelData.appName)
                                        id: cardMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onActivated: NotificationService.openAndClear(histCard.modelData.id)
                                    }

                                    ColumnLayout {
                                        id: cardCol
                                        x: 10; y: 6
                                        width: parent.width - 18
                                        spacing: 3

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            NotifLabel {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: (histCard.isCritical ? "[!] " : "") + (histCard.modelData.summary || histCard.modelData.appName)
                                                color: histCard.isCritical ? Theme.warning : Theme.text
                                                font.pixelSize: Theme.sizeRead
                                            }

                                            NotifLabel {
                                                text: NotificationService.formatTime(histCard.modelData.timestamp)
                                                color: Theme.muted
                                                font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
                                            }
                                            NotifLabel {
                                                text: "✕"; color: hClose.containsMouse ? Theme.text : Theme.textSecondary; font.pixelSize: Theme.sizeRead
                                                PanelAction { id: hClose; label: qsTr("Dismiss notification: %1").arg(histCard.modelData.summary || histCard.modelData.appName); anchors { fill: parent; margins: -6; leftMargin: -9; rightMargin: -9 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onActivated: NotificationService.dismiss(histCard.modelData.id) }
                                            }
                                        }

                                        Text {
                                            textFormat: Text.PlainText; visible: histCard.modelData.body.length > 0
                                            Layout.fillWidth: true
                                            text: histCard.modelData.body
                                            color: Theme.textSecondary
                                            font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeRead
                                            wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                                        }

                                        Flow {
                                            visible: histCard.buttons.length > 0
                                            Layout.fillWidth: true
                                            spacing: 4

                                            Repeater {
                                                model: histCard.buttons
                                                Rectangle {
                                                    id: hAct
                                                    required property var modelData
                                                    width: hActLbl.implicitWidth + 12
                                                    height: 18
                                                    radius: Theme.corner(5)
                                                    color: hActMouse.containsMouse ? Theme.signal : Theme.base
                                                    border.width: 1
                                                    border.color: hActMouse.containsMouse ? Theme.signal : Theme.outline

                                                    NotifLabel {
                                                        id: hActLbl
                                                        anchors.centerIn: parent
                                                        text: hAct.modelData.label
                                                        color: hActMouse.containsMouse ? Theme.base : Theme.text
                                                        font.pixelSize: Theme.sizeRead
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
