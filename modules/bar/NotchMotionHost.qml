pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs.services
import "./NotchFit.js" as NotchFit
import "../island/BarPopoutMath.js" as PM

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

    // One hover surface at a time: when a module popout (clock, volume, net, player via the stage; Bento) is open or the
    // pointer sits on its trigger, the bay's hover morph neither opens nor folds back (it would slide the centre row and
    // reshape the outline the popout grows from). Click on the lip and event peeks still work.
    readonly property bool popoutBusy: Boolean(bar && ((bar.popouts && (bar.popouts.open || bar.popouts.pointerOnTrigger)) || (bar.bentoView || "") !== ""))
    onPopoutBusyChanged: {
        for (let i = 0; i < bayRepeater.count; i++) { const b = bayRepeater.itemAt(i); if (b) b.syncHover() }
    }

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
    function handlesEscape(index) {
        const bay = bayRepeater.itemAt(index)
        return !!bay && bay.isDyn && (bay.pinned || bay.hoverOpen || bay.eventPeek)
    }

    function closeFromKeyboard(index) {
        const bay = bayRepeater.itemAt(index)
        if (!handlesEscape(index)) return false
        bay.closeFromKeyboard()
        return true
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

    // one-line notification / song note in bay 0 (DynamicBar feeds tick into NotchFit.effectiveBay)
    NotchTicker { id: ticker; bar: host.bar; hostBox: host.hostBox; activity: act }
    // the activity pop-up: volume, alerts, songs, timers … (layout.activityPill)
    NotchActivity { id: act; bar: host.bar; hostBox: host.hostBox; ticker: ticker; overWindows: back.overWindows }
    // the news pop-up while a voice talks (layout.news.look)
    NotchNews { id: told; bar: host.bar; hostBox: host.hostBox; ticker: ticker; activity: act }
    readonly property alias news: told
    NotchFrameBack { id: back; bar: host.bar; hostBox: host.hostBox }
    readonly property alias activity: act
    // A popout (BarPopoutStage's module islands, Bento) whose mouth touches a notch hangs from that notch's floor
    // (BarPopoutMath.notchJoin*); here the notch widens with the panel until the whole mouth sits on its floor, any
    // notch, either side, scaled by the panel's open progress so both open and close together.
    readonly property var reaches: {
        const b = host.bar, hb = host.hostBox, out = []
        if (!b || !hb || b.shape !== "notch") return out
        const add = (j, p) => {
            const r = p > 0.001 ? PM.notchReach(j, hb.x + 2, hb.x + hb.width - 2) : null
            if (!r) return
            const o = out[r.i]
            const run = Math.min(o && o.run !== undefined ? o.run : Infinity, r.run !== undefined ? r.run : Infinity)
            out[r.i] = { p: Math.max(o ? o.p : 0, p), boxW: hb.width, run: isFinite(run) ? run : undefined,
                         x0: Math.min(o ? o.x0 : Infinity, r.x0 - hb.x), x1: Math.max(o ? o.x1 : -Infinity, r.x1 - hb.x) }
        }
        const pn = b.bentoPanel, st = b.popouts
        if (pn && pn.notchJoin && (b.bentoView !== "" || pn.closing)) add(pn.notchJoin, PM.growth(pn.openT, Theme.motionStyle))
        if (st && st.notchJoin) add(st.notchJoin, PM.growth(st.reveal, Theme.motionStyle))
        return out
    }
    function tickFor(i) {
        const rc = host.reaches[i] || null, tk = i === 0 ? [told.tick, act.tick, ticker.tick].reduceRight((o, t) => t ? Object.assign({}, t, { also: o }) : o, null) : null
        return rc ? Object.assign({}, tk || {}, { reach: rc }) : tk
    }
    readonly property bool reshaping: ticker.tick !== null || act.tick !== null || told.tick !== null || host.reaches.length > 0
    readonly property bool tickerArmed: ticker.armed || act.armed || told.mine
    readonly property real tickerDepth: Math.max(ticker.maxExtraDepth, act.maxDepth, told.maxDepth)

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
        id: bayRepeater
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
            // a bay holding modules is a dock: hover never folds it away from under the pointer (events and click still do)
            readonly property bool docked: Boolean(cfg && Array.isArray(cfg.modules) && cfg.modules.length > 0)
            readonly property bool hasModules: docked || (index === 0 && Boolean(host.bar && host.bar.nmModules && host.bar.nmModules.length > 0))
            readonly property bool canExpand: hasModules || behavior === "fold-away"
            readonly property bool dockedContentVisible: baySlot.docked && baySlot.liveBay.depth >= 12
            readonly property bool watchAgents: isDyn && events.indexOf("agents") >= 0
            readonly property bool hoverEnabled: trigger === "hover" || trigger === "hover+click"
            readonly property bool clickEnabled: trigger === "click" || trigger === "hover+click"
            function togglePin() {
                if (Ui.editMode || !isDyn || !canExpand) return
                pinned = !pinned
                if (!pinned) hoverOpen = false
            }
            function closeFromKeyboard() {
                pinned = false
                hoverOpen = false
                eventPeek = false
                openTimer.stop()
                closeTimer.stop()
                peekTimer.stop()
                lipMa.forceActiveFocus(Qt.ShortcutFocusReason)
            }

            property bool hovered: false
            property bool hoverOpen: false
            property bool pinned: false
            property bool eventPeek: false
            readonly property bool effHovered: hovered || lipMa.containsMouse || (islandSlot && Boolean(host.bar && host.bar.notchHovered))
            readonly property bool effPinned: pinned || (islandSlot && Boolean(host.bar && host.bar.notchPinned))
            readonly property bool agentsNeed: watchAgents && HerdrService.needsYouCount > 0
            readonly property bool _bayActive: hoverOpen || effPinned || eventPeek || agentsNeed
                || Boolean(host.bar && host.bar.bayHasOpenOverlay && host.bar.bayHasOpenOverlay(baySlot.index))
                || (Ui.previewNotch && (!Ui.previewNotchBarId || Ui.previewNotchBarId === host.bar.barId))
            // fold-away collapses at progress=1, so editMode keeps it at progress=0 where its cut stays visible
            readonly property bool triggered: isDyn && (Ui.editMode ? behavior !== "fold-away" : _bayActive)
            property real progress: triggered ? 1.0 : 0.0
            Behavior on progress { NumberAnimation { duration: Theme.animMs(baySlot.triggered ? 220 : 155); easing.type: baySlot.triggered ? Easing.OutCubic : Easing.InCubic } }

            onProgressChanged: host.setProgress(index, progress)
            onEventPeekChanged: if (index === 0 && host.bar && host.bar.notchEventPeek !== eventPeek) host.bar.notchEventPeek = eventPeek
            onIsDynChanged: if (!isDyn) {
                pinned = false; hoverOpen = false; eventPeek = false
                host.setProgress(index, 0)
            }
            function syncHover() {
                if (!isDyn || !canExpand || Ui.editMode || !hoverEnabled || (behavior === "fold-away" && docked)) return
                if (effHovered && !host.popoutBusy) {
                    closeTimer.stop()
                    if (!hoverOpen) {
                        if (host.bar.nmOpenMs <= 0) hoverOpen = true
                        else openTimer.restart()
                    }
                } else {
                    openTimer.stop()
                    if (hoverOpen && host.popoutBusy) closeTimer.stop()          // hold still under an open popout
                    else if (hoverOpen && !effHovered) closeTimer.restart()
                }
            }
            onEffHoveredChanged: syncHover()

            QtObject {
                property bool holding: baySlot.watchAgents
                onHoldingChanged: HerdrService.users += holding ? 1 : -1
                Component.onDestruction: if (holding) HerdrService.users--
            }
            Timer { id: openTimer; interval: Math.max(1, host.bar ? host.bar.nmOpenMs : 60); onTriggered: if (baySlot.effHovered && !host.popoutBusy) baySlot.hoverOpen = true }
            Timer { id: closeTimer; interval: host.bar ? host.bar.nmCloseMs : 650; onTriggered: if (!baySlot.effHovered && !host.popoutBusy) baySlot.hoverOpen = false }
            Timer { id: peekTimer; interval: host.bar ? host.bar.nmHoldMs : 3000; onTriggered: baySlot.eventPeek = false }

            Connections {
                target: Ui
                function onEditModeChanged() {
                    if (!Ui.editMode) return
                    baySlot.hovered = false; baySlot.hoverOpen = false; baySlot.pinned = false; baySlot.eventPeek = false
                    openTimer.stop(); closeTimer.stop(); peekTimer.stop()
                }
            }
            Connections {
                target: host
                function onBarEvent(kind) {
                    if (!baySlot.isDyn || !baySlot.canExpand || Ui.editMode || !host._ready) return
                    if (!ContextProfile.allows(kind, "")) return
                    if (baySlot.events.indexOf(kind) < 0) return
                    if (baySlot.index === 0 && (ticker.handles(kind) || act.handles(kind))) return   // the ticker shows it, a few px instead of fully open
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
                    host.contentWidthOf(index), host.tickFor(index)), host.hostBox.width)
                : restBay

            anchors.fill: parent
            visible: baySlot.cfg !== null && baySlot.isDyn

            Item {
                id: hoverZone
                x: Math.max(0, baySlot.liveBay.x0 - 18)
                y: (host.bar && host.bar.isBottom) ? Math.max(0, host.hostBox.height - host.bar.barH - Math.max(20, baySlot.liveBay.depth)) : 0
                width: Math.min(host.hostBox.width - x, baySlot.liveBay.width + 36)
                height: (host.bar ? host.bar.barH : 32) + Math.max(20, baySlot.liveBay.depth)
                HoverHandler {
                    enabled: baySlot.isDyn && baySlot.canExpand && baySlot.hoverEnabled && !Ui.editMode
                    onHoveredChanged: baySlot.hovered = hovered
                }
            }

            Rectangle {
                id: lipPill
                objectName: "notchMotionLip"
                // hidden while the notch text, empty non-foldaway bay, or occupied docked bay modules cover the bay
                visible: baySlot.isDyn && baySlot.canExpand && !Ui.editMode && !(baySlot.dockedContentVisible && baySlot.behavior !== "fold-away") && !(baySlot.index === 0 && (ticker.open || act.open || told.open))
                x: Math.round(Math.max(8, Math.min(host.hostBox.width - width - 8, baySlot.liveBay.cx - width / 2)))
                y: (host.bar && host.bar.isBottom)
                    ? Math.round(host.hostBox.height - host.bar.barH - Math.max(0, baySlot.liveBay.depth) + 2)
                    : ((host.bar ? host.bar.barH : 32) + Math.max(0, baySlot.liveBay.depth) - 4)
                width: 32; height: 3; radius: 1.5
                color: (baySlot.pinned || baySlot.eventPeek || baySlot.agentsNeed) ? Theme.signal
                     : (baySlot.hovered || lipMa.containsMouse) ? Theme.text : Theme.hairline
                opacity: (baySlot.pinned || baySlot.hovered || lipMa.containsMouse) ? 0.95 : 0.72
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -3
                    visible: lipMa.activeFocus
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.signal
                }
                MouseArea {
                    id: lipMa
                    anchors.fill: parent; anchors.margins: -10.5
                    enabled: !Ui.editMode && baySlot.isDyn && lipPill.visible
                    // keep eligibility while focused; the handlers below move focus to the host first
                    activeFocusOnTab: lipMa.activeFocus || (enabled && visible)
                    onEnabledChanged: if (!enabled && lipMa.activeFocus) Qt.callLater(() => host.forceActiveFocus())
                    Connections {
                        target: Ui
                        function onEditModeChanged() { if (Ui.editMode && lipMa.activeFocus) Qt.callLater(() => host.forceActiveFocus()) }
                    }
                    acceptedButtons: baySlot.clickEnabled ? Qt.LeftButton : Qt.NoButton
                    hoverEnabled: true
                    cursorShape: baySlot.clickEnabled && enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: "Toggle notch bay " + (baySlot.index + 1)
                    Accessible.checked: baySlot.pinned
                    Accessible.onPressAction: baySlot.togglePin()
                    Keys.onSpacePressed: baySlot.togglePin()
                    Keys.onReturnPressed: baySlot.togglePin()
                    Keys.onEnterPressed: baySlot.togglePin()
                    Keys.onShortcutOverride: event => {
                        if (event.key === Qt.Key_Escape && host.handlesEscape(baySlot.index)) event.accepted = true
                    }
                    Keys.onEscapePressed: event => event.accepted = host.closeFromKeyboard(baySlot.index)
                    onClicked: baySlot.togglePin()
                }
            }
        }
    }
}
