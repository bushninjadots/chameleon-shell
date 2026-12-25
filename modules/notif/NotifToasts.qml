pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "./ToastPlace.js" as ToastPlace

PanelWindow {
    required property var drawer
    id: toastWin
    readonly property var visibleToasts: (ContextProfile.quiet || Ui.notchOwnsNotifications || ActivityService.ownsNotifications)
        ? NotificationService.activeToasts.filter(t => t.urgency === "critical")
        : NotificationService.activeToasts
    visible: !Ui.notificationsOpen
             && !ContextProfile.hideAllToasts && visibleToasts.length > 0
    screen: toastWin.drawer.screenNow
    anchors { top: true; right: true }
    margins {
        top: toastWin.drawer.topClearance
        right: ToastPlace.rightMargin(Ui.cornerPanels, toastWin.screen ? toastWin.screen.name : "", toastWin.screen ? toastWin.screen.width : 0,
            toastWin.implicitWidth, Ui.panelInset, Ui.panelGap)
    }
    implicitWidth: 332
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
    // a burst: the first card shows at once, then the list is read again at most every 120 ms, so cards that would be
    // pushed out before anyone sees them are never built
    function queueSync() { if (syncGap.running) syncGap.again = true; else { syncToasts(); syncGap.start() } }
    Timer { id: syncGap; property bool again: false; interval: 120; onTriggered: if (again) { again = false; toastWin.syncToasts(); start() } }
    function syncToasts() {
        const ids = toastWin.visibleToasts.map(t => t.id)
        let marked = false
        for (let i = 0; i < toastModel.count; i++)
            if (!toastModel.get(i).leaving && ids.indexOf(toastModel.get(i).nid) < 0) { toastModel.setProperty(i, "leaving", true); marked = true }
        if (marked && !leaveTimer.running) leaveTimer.start()   // never put off by the next arrival
        for (let i = toastModel.count - 1, n = 0; i >= 0; i--) if (toastModel.get(i).leaving && ++n > 3) toastModel.remove(i)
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
        function onActiveToastsChanged() { toastWin.queueSync() }
    }
    Connections {
        target: Ui
        function onNotchOwnsNotificationsChanged() { toastWin.queueSync() }
    }
    Connections {
        target: ActivityService
        function onOwnsNotificationsChanged() { toastWin.queueSync() }
    }
    Connections {
        target: ContextProfile
        function onQuietChanged() { toastWin.queueSync() }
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

            Item {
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
                readonly property bool opens: (modelData.actions || []).some(a => a.id === "default")   // a click on the card does that one
                readonly property var buttons: (modelData.actions || []).filter(a => a.id !== "default")
                readonly property bool isCritical: modelData.urgency === "critical"
                readonly property int durationMs: 5000
                property real remainingMs: durationMs
                readonly property bool hovered: cardHover.hovered || hoverArea.containsMouse

                width: toastCol.width
                height: Math.max(52, bodyCol.implicitHeight + 22)

                // a sender replacing the notification (new snapshot timestamp) restarts its countdown
                onStampChanged: if (stamp > 0) countdown.restart()

                // auto-dismiss countdown: never for a critical one, which stays until it is clicked; pauses while hidden, hovered or replying; dismisses only on natural completion
                NumberAnimation {
                    id: countdown
                    target: toastCard; property: "remainingMs"
                    from: toastCard.durationMs; to: 0; duration: toastCard.durationMs
                    running: true
                    paused: running && (toastCard.isCritical || !(toastWin.visible && !toastCard.hovered && !replyInput.activeFocus))
                    onFinished: if (toastCard.remainingMs <= 0) NotificationService.dismissToast(toastCard.modelData.id)
                }

                HoverHandler { id: cardHover; enabled: toastWin.visible; blocking: false }

                AdaptiveContainer {
                    id: cardFrame
                    anchors.fill: parent
                    barId: "top"; edge: "none"; fillMode: inh("fill", "glass") === "none" ? "glass" : inh("fill", "glass")
                    panelOpacity: inh("opacity", 0.86)
                    radius: Theme.corner(10); chamfer: Math.min(inh("chamferSize", 0), 8); borderMode: "hairline"
                    borderColorName: toastCard.isCritical ? "warning" : inh("borderColor", "")
                    strokeColor: toastCard.isCritical ? Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.58)
                                                      : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)

                    Rectangle {
                        anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 }
                        height: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10); Accessible.ignored: true
                    }

                    Rectangle {
                        x: 2; y: 10; width: 2; height: Math.max(12, parent.height - 20); radius: 1; Accessible.ignored: true
                        color: toastCard.isCritical ? Theme.warning
                             : (toastCard.hovered ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14))
                        Behavior on color { ColorAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
                    }

                    InkPointerReaction {
                        anchors { fill: parent; margins: cardFrame.chamfer / 2 }
                        active: toastCard.hovered; showRail: false; radius: Theme.corner(10)
                        accent: toastCard.isCritical ? Theme.warning : Theme.signal
                    }

                    PanelAction {
                        id: hoverArea; label: toastCard.opens ? qsTr("Open notification") : qsTr("Hide notification toast")
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onActivated: NotificationService.openToast(toastCard.modelData.id)
                    }

                    ColumnLayout {
                        id: bodyCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 12; rightMargin: 12; topMargin: 10 }
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true; spacing: 6

                            Rectangle {
                                visible: toastCard.isCritical; width: critTag.implicitWidth + 8; height: 15; radius: Theme.corner(4)
                                color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.18)
                                border.width: 1; border.color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.55)
                                NotifLabel { id: critTag; anchors.centerIn: parent; text: "[!]"; color: Theme.warning; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                            }

                            HazardBar { visible: toastCard.isCritical; variant: "warning"; Layout.preferredWidth: 34; Layout.preferredHeight: 6; Accessible.ignored: true }

                            NotifLabel {
                                Layout.fillWidth: true; elide: Text.ElideRight
                                text: (toastCard.modelData.appName || qsTr("System")).toUpperCase()
                                color: toastCard.isCritical ? Theme.warning : Theme.textSecondary
                                font.pixelSize: Theme.sizeXs; font.weight: Font.DemiBold; font.letterSpacing: 0.7
                            }

                            Rectangle {
                                width: 18; height: 18; radius: Theme.corner(5)
                                color: closeAct.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) : "transparent"
                                NotifLabel { anchors.centerIn: parent; text: "✕"; color: closeAct.containsMouse ? Theme.text : Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                                PanelAction {
                                    id: closeAct; label: qsTr("Dismiss notification")
                                    anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onActivated: NotificationService.dismiss(toastCard.modelData.id)
                                }
                            }
                        }

                        NotifLabel {
                            Layout.fillWidth: true; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap
                            text: toastCard.modelData.summary || toastCard.modelData.appName
                            color: toastCard.isCritical ? Theme.warning : Theme.text
                            font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold
                        }

                        Text {
                            textFormat: Text.PlainText
                            visible: toastCard.modelData.body.length > 0; Layout.fillWidth: true
                            text: toastCard.modelData.body; color: Theme.textSecondary
                            font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeSm
                            wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                        }

                        Flow {
                            visible: toastCard.buttons.length > 0; Layout.fillWidth: true; spacing: 4
                            Repeater {
                                model: toastCard.buttons
                                Rectangle {
                                    id: actBtn; required property var modelData
                                    width: actLbl.implicitWidth + 14; height: 20; radius: Theme.corner(6)
                                    color: actMouse.containsMouse ? Theme.signal : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                                    border.width: 1; border.color: actMouse.containsMouse ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
                                    NotifLabel { id: actLbl; anchors.centerIn: parent; text: actBtn.modelData.label.toUpperCase(); color: actMouse.containsMouse ? Theme.base : Theme.text; font.pixelSize: Theme.sizeXs }
                                    PanelAction {
                                        id: actMouse; label: qsTr("Run notification action")
                                        anchors.fill: parent; anchors.topMargin: -3; anchors.bottomMargin: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onActivated: NotificationService.invokeAction(toastCard.modelData.id, actBtn.modelData.id)
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: toastCard.modelData.hasInlineReply === true; Layout.fillWidth: true; implicitHeight: 24; radius: Theme.corner(6)
                            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                            border.width: 1; border.color: replyInput.activeFocus ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
                            TextInput {
                                id: replyInput
                                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                verticalAlignment: Text.AlignVCenter; color: Theme.text
                                selectionColor: Theme.signal; selectedTextColor: Theme.base
                                font.family: Theme.font; font.pixelSize: Theme.sizeXs; clip: true
                                Keys.onReturnPressed: if (replyInput.text.trim().length > 0) { NotificationService.sendInlineReply(toastCard.modelData.id, replyInput.text); replyInput.clear() }
                                Text {
                                    visible: replyInput.text.length === 0; anchors.verticalCenter: parent.verticalCenter
                                    textFormat: Text.PlainText
                                    text: toastCard.modelData.inlineReplyPlaceholder || qsTr("Reply…")
                                    color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeXs
                                }
                            }
                        }

                        Rectangle {
                            visible: !toastCard.isCritical
                            Layout.fillWidth: true; implicitHeight: 2; radius: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
                            Rectangle { width: Math.max(0, Math.round(parent.width * (toastCard.remainingMs / toastCard.durationMs))); height: 2; radius: 1; color: Theme.signal }
                        }
                    }
                }
            }
        }
    }
}
