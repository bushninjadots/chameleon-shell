pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

PanelWindow {
    required property var drawer
    id: toastWin
    visible: !NotificationService.dnd && !Ui.notificationsOpen && NotificationService.activeToasts.length > 0
    screen: toastWin.drawer.screenNow
    anchors { top: true; right: true }
    margins { top: toastWin.drawer.topClearance; right: 14 }
    implicitWidth: 320
    implicitHeight: Math.max(1, toastCol.implicitHeight + 8)
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-toasts"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: NotificationService.activeToasts.some(t => t.hasInlineReply) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Toast rows keyed by notification id: activeToasts is a fresh JS array on every change, and handing that
    // to the Repeater would rebuild every card (restarting countdowns, wiping reply drafts). Sync by id instead.
    ListModel { id: toastModel }
    function syncToasts() {
        const ids = NotificationService.activeToasts.map(t => t.id)
        for (let i = toastModel.count - 1; i >= 0; i--)
            if (ids.indexOf(toastModel.get(i).nid) < 0) toastModel.remove(i)
        for (let j = 0; j < ids.length; j++) {
            if (j < toastModel.count && toastModel.get(j).nid === ids[j]) continue
            let k = -1
            for (let m = j + 1; m < toastModel.count; m++) if (toastModel.get(m).nid === ids[j]) { k = m; break }
            if (k >= 0) toastModel.move(k, j, 1)
            else toastModel.insert(j, { nid: ids[j] })
        }
    }
    function entryFor(id) {
        const list = NotificationService.activeToasts
        for (let i = 0; i < list.length; i++) if (list[i].id === id) return list[i]
        // briefly between a list change and syncToasts() removing the row
        return { id: id, appName: "", summary: "", body: "", urgency: "normal", actions: [], hasInlineReply: false, timestamp: 0 }
    }
    Connections {
        target: NotificationService
        function onActiveToastsChanged() { toastWin.syncToasts() }
    }
    Component.onCompleted: syncToasts()

    Column {
        id: toastCol
        width: parent.width
        spacing: 8

        Repeater {
            model: toastModel

            HudFrame {
                id: toastCard
                required property int nid
                readonly property var modelData: toastWin.entryFor(nid)
                readonly property real stamp: modelData.timestamp
                readonly property bool isCritical: modelData.urgency === "critical"
                readonly property int durationMs: isCritical ? 8000 : 5000
                property real remainingMs: durationMs
                property bool hovered: hoverArea.containsMouse

                width: toastCol.width
                tagText: "SYS.ALERT // " + modelData.appName.toUpperCase()
                frameStyle: isCritical ? "cockpit" : (toastWin.drawer.cockpit ? "cockpit" : "hairline")
                isAlert: isCritical
                showFooter: false

                // a sender replacing the notification (new snapshot timestamp) restarts its countdown
                onStampChanged: if (stamp > 0) countdown.restart()

                // auto-dismiss countdown: pauses while hidden, hovered or replying; dismisses only on natural completion
                NumberAnimation {
                    id: countdown
                    target: toastCard; property: "remainingMs"
                    from: toastCard.durationMs; to: 0; duration: toastCard.durationMs
                    running: true
                    paused: running && !(toastWin.visible && !toastCard.hovered && !replyInput.activeFocus)
                    onFinished: if (toastCard.remainingMs <= 0) NotificationService.dismissToast(toastCard.modelData.id)
                }

                Item {
                    width: toastCard.width - toastCard.padding * 2
                    height: bodyCol.implicitHeight

                    PanelAction {
                        label: qsTr("Hide notification toast")
                        id: hoverArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onActivated: NotificationService.dismissToast(toastCard.modelData.id)
                    }

                    ColumnLayout {
                        id: bodyCol
                        width: parent.width
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            NotifLabel {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: toastCard.modelData.summary || toastCard.modelData.appName
                                color: toastCard.isCritical ? Theme.warning : Theme.text
                                font.pixelSize: Theme.sizeMd
                            }

                            NotifLabel {
                                text: "✕"
                                color: Theme.textSecondary
                                font.pixelSize: Theme.sizeXs
                                PanelAction {
                                    label: qsTr("Dismiss notification")
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onActivated: NotificationService.dismiss(toastCard.modelData.id)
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

                                    NotifLabel {
                                        id: actLbl
                                        anchors.centerIn: parent
                                        text: actBtn.modelData.label.toUpperCase()
                                        color: actMouse.containsMouse ? Theme.base : Theme.text
                                        font.pixelSize: Theme.sizeXs
                                    }

                                    PanelAction {
                                        label: qsTr("Run notification action")
                                        id: actMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onActivated: NotificationService.invokeAction(toastCard.modelData.id, actBtn.modelData.id)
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
                                    if (replyInput.text.trim().length > 0) {
                                        NotificationService.sendInlineReply(toastCard.modelData.id, replyInput.text)
                                        replyInput.clear()
                                    }
                                }

                                Text {
                                    visible: replyInput.text.length === 0
                                    text: toastCard.modelData.inlineReplyPlaceholder || "REPLY..."
                                    color: Theme.textSecondary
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
