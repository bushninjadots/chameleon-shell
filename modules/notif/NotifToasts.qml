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
    visible: !NotificationService.dnd && !Ui.notificationsOpen && !ActivityService.ownsNotifications
             && !ContextProfile.hideAllToasts && NotificationService.activeToasts.length > 0
             && (!ContextProfile.quiet || NotificationService.activeToasts.some(t => t.urgency === "critical"))
    screen: toastWin.drawer.screenNow
    anchors { top: true; right: true }
    margins { top: toastWin.drawer.topClearance; right: 14 }
    implicitWidth: 320
    // the surface keeps its old height until the cards below a dismissed one have glided up: shrinking it at once
    // makes Hyprland squash the buffer mid-move (R8)
    property real _hold: 0
    property real _lastH: 0
    implicitHeight: Math.max(1, Math.max(toastCol.implicitHeight, _hold) + 8)
    Timer { id: holdTimer; interval: Theme.animMs(240); onTriggered: toastWin._hold = 0 }
    exclusiveZone: 0
    exclusionMode: ExclusionMode.Ignore   // topClearance already clears the bar; Normal let Hyprland push it down a second time
    color: "transparent"
    WlrLayershell.namespace: "chameleon-toasts"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: NotificationService.activeToasts.some(t => t.hasInlineReply) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Toast rows keyed by notification id: activeToasts is a fresh JS array on every change, and handing that
    // to the Repeater would rebuild every card (restarting countdowns, wiping reply drafts). Sync by id instead.
    // A dismissed row is marked `leaving` first (the card fades and slides out), then removed, so the cards
    // below glide up into its place instead of jumping (inspiration round 2, R8).
    ListModel { id: toastModel }
    function liveIndex(j) {   // model index of the j-th row that is not leaving (count when there are fewer)
        let n = -1
        for (let i = 0; i < toastModel.count; i++) if (!toastModel.get(i).leaving && ++n === j) return i
        return toastModel.count
    }
    function syncToasts() {
        const ids = NotificationService.activeToasts.map(t => t.id)
        let marked = false
        for (let i = 0; i < toastModel.count; i++)
            if (!toastModel.get(i).leaving && ids.indexOf(toastModel.get(i).nid) < 0) { toastModel.setProperty(i, "leaving", true); marked = true }
        if (marked) leaveTimer.restart()
        for (let j = 0; j < ids.length; j++) {
            const pos = liveIndex(j)
            if (pos < toastModel.count && toastModel.get(pos).nid === ids[j]) continue
            let k = -1
            for (let m = 0; m < toastModel.count; m++) if (!toastModel.get(m).leaving && toastModel.get(m).nid === ids[j]) { k = m; break }
            if (k >= 0) toastModel.move(k, pos, 1)
            else toastModel.insert(pos, { nid: ids[j], leaving: false })
        }
    }
    Timer {
        id: leaveTimer
        interval: Theme.animMs(160)
        onTriggered: { for (let i = toastModel.count - 1; i >= 0; i--) if (toastModel.get(i).leaving) toastModel.remove(i) }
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
        onImplicitHeightChanged: {
            if (implicitHeight < toastWin._lastH && !Theme.reducedMotion) { toastWin._hold = toastWin._lastH; holdTimer.restart() }
            toastWin._lastH = implicitHeight
        }
        // followers glide into the gap; new toasts slide in from the edge (Column moves positions only, never size)
        move: Transition { NumberAnimation { property: "y"; duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
        add: Transition { NumberAnimation { property: "x"; from: 24; to: 0; duration: Theme.animMs(180); easing.type: Easing.OutCubic } }

        Repeater {
            model: toastModel

            HudFrame {
                id: toastCard
                required property int nid
                required property bool leaving
                // the service drops the entry before the card has left: keep showing the last real one
                readonly property var live: toastWin.entryFor(nid)
                property var last: null
                readonly property var modelData: live.timestamp > 0 ? live : (last || live)
                opacity: leaving ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
                transform: Translate { x: toastCard.leaving ? 24 : 0; Behavior on x { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.InCubic } } }
                onLiveChanged: if (live.timestamp > 0) last = live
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
                                        anchors.topMargin: -3
                                        anchors.bottomMargin: -3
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
