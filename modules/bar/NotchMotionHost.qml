pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs.services
import "./NotchFit.js" as NotchFit

// NotchMotionHost — independent per-notch expand/auto-hide animation controller, hover sensors,
// condition listeners (music, volume, notifications, workspaces, Herdr agents), and tactile lip indicators.
Item {
    id: host
    required property var bar
    required property Item hostBox

    anchors.fill: parent

    property var progressMap: ({})
    property var contentWidths: ({})
    property var _pendingWidths: ({})
    property bool _widthFlushQueued: false
    property bool _ready: false
    Timer { interval: 1500; running: true; onTriggered: host._ready = true }

    readonly property bool anyDynamic: {
        const list = bar ? bar.baseNotches : []
        for (let i = 0; i < list.length; i++) {
            const beh = (list[i] && list[i].behavior) ? list[i].behavior : bar.nmBehavior
            if (beh && beh !== "static") return true
        }
        return false
    }

    function progressOf(idx) {
        const v = progressMap[idx]
        return v !== undefined ? Number(v) : 0
    }
    function setProgress(idx, val) {
        if (Math.abs(progressOf(idx) - val) < 0.002) return
        const next = Object.assign({}, progressMap)
        next[idx] = val
        progressMap = next
    }
    function contentWidthOf(idx) {
        return Number(contentWidths[idx] || 0)
    }
    function noteContentWidth(idx, w) {
        const nw = Math.ceil(Math.max(0, Number(w) || 0))
        if (Math.abs(contentWidthOf(idx) - nw) < 2 && _pendingWidths[idx] === undefined) return
        if (_pendingWidths[idx] !== undefined && Math.abs(_pendingWidths[idx] - nw) < 2) return
        const next = Object.assign({}, _pendingWidths)
        next[idx] = nw
        _pendingWidths = next
        if (!_widthFlushQueued) { _widthFlushQueued = true; Qt.callLater(host.flushContentWidths) }
    }
    function flushContentWidths() {
        _widthFlushQueued = false
        const keys = Object.keys(_pendingWidths)
        if (keys.length === 0) return
        const next = Object.assign({}, contentWidths, _pendingWidths)
        _pendingWidths = ({})
        contentWidths = next
    }

    signal barEvent(string kind)
    Connections {
        target: NotificationService
        function onUnreadCountChanged() { if (NotificationService.unreadCount > 0) host.barEvent("notifications") }
    }
    Connections {
        target: AudioService
        function onVolumeChanged() { host.barEvent("volume") }
        function onMutedChanged() { host.barEvent("volume") }
    }
    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() { host.barEvent("workspace") }
    }
    Connections {
        target: Mpris.players
        function onValuesChanged() { host.barEvent("music") }
    }
    Connections {
        target: HerdrService
        function onUnseenFinishedCountChanged() { if (HerdrService.unseenFinishedCount > 0) host.barEvent("agents") }
    }

    Repeater {
        model: 6
        Item {
            id: baySlot
            required property int index
            readonly property var cfg: (host.bar && index < host.bar.baseNotches.length) ? host.bar.baseNotches[index] : null
            readonly property bool islandSlot: index === 0 && cfg === null && Boolean(host.bar && !host.bar.single && host.bar.centerFlush)
            readonly property string behavior: (cfg && cfg.behavior) ? cfg.behavior : (host.bar ? host.bar.nmBehavior : "static")
            readonly property string trigger: (cfg && cfg.trigger) ? cfg.trigger : (host.bar ? host.bar.nmTrigger : "hover+click")
            readonly property var events: (cfg && Array.isArray(cfg.events)) ? cfg.events : (host.bar ? host.bar.nmEvents : [])
            readonly property bool isDyn: (cfg !== null || islandSlot) && behavior !== "static"
            readonly property bool watchAgents: isDyn && events.indexOf("agents") >= 0
            readonly property bool hoverEnabled: trigger === "hover" || trigger === "hover+click"
            readonly property bool clickEnabled: trigger === "click" || trigger === "hover+click"

            property bool hovered: false
            property bool hoverOpen: false
            property bool pinned: false
            property bool eventPeek: false
            readonly property bool effHovered: hovered || (islandSlot && Boolean(host.bar && host.bar.notchHovered))
            readonly property bool effPinned: pinned || (islandSlot && Boolean(host.bar && host.bar.notchPinned))
            readonly property bool agentsNeed: watchAgents && HerdrService.needsYouCount > 0
            readonly property bool triggered: isDyn && (hoverOpen || effPinned || eventPeek || agentsNeed
                || (host.bar && host.bar.anyExpanderOpen)
                || (Ui.previewNotch && (!Ui.previewNotchBarId || Ui.previewNotchBarId === host.bar.barId))
                || Ui.editMode)
            property real progress: triggered ? 1.0 : 0.0
            Behavior on progress { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }

            onProgressChanged: host.setProgress(index, progress)
            onEventPeekChanged: if (index === 0 && host.bar && host.bar.notchEventPeek !== eventPeek) host.bar.notchEventPeek = eventPeek
            onIsDynChanged: if (!isDyn) {
                pinned = false; hoverOpen = false; eventPeek = false
                host.setProgress(index, 0)
            }
            onEffHoveredChanged: {
                if (!isDyn || Ui.editMode || !hoverEnabled) return
                if (effHovered) {
                    closeTimer.stop()
                    if (!hoverOpen) {
                        if (host.bar.nmOpenMs <= 0) hoverOpen = true
                        else openTimer.restart()
                    }
                } else {
                    openTimer.stop()
                    if (hoverOpen) closeTimer.restart()
                }
            }

            QtObject {
                property bool holding: baySlot.watchAgents
                onHoldingChanged: HerdrService.users += holding ? 1 : -1
                Component.onDestruction: if (holding) HerdrService.users--
            }
            Timer { id: openTimer; interval: Math.max(1, host.bar ? host.bar.nmOpenMs : 60); onTriggered: if (baySlot.effHovered) baySlot.hoverOpen = true }
            Timer { id: closeTimer; interval: host.bar ? host.bar.nmCloseMs : 650; onTriggered: if (!baySlot.effHovered) baySlot.hoverOpen = false }
            Timer { id: peekTimer; interval: host.bar ? host.bar.nmHoldMs : 3000; onTriggered: baySlot.eventPeek = false }

            Connections {
                target: host
                function onBarEvent(kind) {
                    if (!baySlot.isDyn || Ui.editMode || !host._ready) return
                    if (baySlot.events.indexOf(kind) < 0) return
                    baySlot.eventPeek = true
                    peekTimer.restart()
                }
            }

            readonly property var restBay: cfg ? NotchFit.bay(cfg, host.hostBox.width) : ({ x0: 0, width: 0, cx: 0, depth: 0 })
            readonly property var liveBay: cfg
                ? NotchFit.bay(NotchFit.effectiveBay(cfg, baySlot.progress,
                    host.bar ? host.bar.nmBehavior : "static",
                    host.bar ? host.bar.nmExtDepth : 22,
                    host.bar ? host.bar.nmExtWidth : 140,
                    host.contentWidthOf(index)), host.hostBox.width)
                : restBay

            anchors.fill: parent
            visible: baySlot.cfg !== null && baySlot.isDyn

            Item {
                id: hoverZone
                x: Math.max(0, baySlot.restBay.x0 - 18)
                y: (host.bar && host.bar.isBottom) ? Math.max(0, host.hostBox.height - host.bar.barH - Math.max(20, baySlot.restBay.depth)) : 0
                width: Math.min(host.hostBox.width - x, baySlot.restBay.width + 36)
                height: (host.bar ? host.bar.barH : 32) + Math.max(20, baySlot.restBay.depth)
                HoverHandler {
                    enabled: baySlot.isDyn && baySlot.hoverEnabled && !Ui.editMode
                    onHoveredChanged: baySlot.hovered = hovered
                }
            }

            Rectangle {
                id: lipPill
                objectName: "notchMotionLip"
                visible: baySlot.isDyn && !Ui.editMode
                x: Math.round(Math.max(8, Math.min(host.hostBox.width - width - 8, baySlot.liveBay.cx - width / 2)))
                y: (host.bar && host.bar.isBottom) ? 2 : ((host.bar ? host.bar.barH : 32) + Math.max(0, baySlot.liveBay.depth) - 4)
                width: 32; height: 3; radius: 1.5
                color: (baySlot.pinned || baySlot.eventPeek || baySlot.agentsNeed) ? Theme.signal
                     : (baySlot.hovered || lipMa.containsMouse) ? Theme.text : Theme.hairline
                opacity: (baySlot.pinned || baySlot.hovered || lipMa.containsMouse) ? 0.95 : 0.72
                MouseArea {
                    id: lipMa
                    anchors.fill: parent; anchors.margins: -6
                    enabled: baySlot.clickEnabled && !Ui.editMode
                    hoverEnabled: true
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (baySlot.pinned) { baySlot.pinned = false; baySlot.hoverOpen = false }
                        else baySlot.pinned = true
                    }
                }
            }
        }
    }
}
