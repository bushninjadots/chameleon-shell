pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "BarPopoutMath.js" as M

// BarPopoutStage — single shared popout panel gliding behind DynamicBar (chameleon-x3l).
// Adapted from quickshell-dots Popouts.qml + Bar.qml for Chameleon top & bottom bars.
Item {
    id: root
    required property var bar

    property string current: ""
    property bool pinned: false
    property bool keyboardOpened: false
    property var _busySources: ({})
    readonly property bool busy: Object.keys(_busySources).length > 0
    readonly property bool open: current !== ""
    readonly property Item hitbox: reveal > 0 ? panel : null
    readonly property int flare: 14
    readonly property int overlap: 6
    readonly property bool isBottom: Boolean(bar && bar.isBottom)
    readonly property bool continuousBar: bar ? (bar.shape === "full" || bar.shape === "notch" || bar.shape === "pill" || bar.bezelMerged) : false
    readonly property int corner: Math.min(18, Math.max(4, Math.round(Number(ShellState.barValue(bar.barId, "cornerRadius")) || 8) + 4))
    readonly property real maxBodyH: Math.max(160, (bar && bar.screen ? bar.screen.height : 900) * 0.62 - 60)

    property string shownName: ""
    property bool instant: false
    property real center: 0
    property real drawnCenter: center
    property real reveal: 0
    property var triggers: []        // [{ name, item, host }]
    property var pending: null
    property var queued: null
    property Item currentItem: null
    property var currentHost: null
    property var lastPointer: null

    readonly property var pageMap: ({ time: timePage, volume: volumePage, net: netPage, player: playerPage, library: libraryPage })
    readonly property Item page: pageMap[shownName] || null
    readonly property bool cockpit: bar ? ((ShellState.bar(bar.barId).shape || "") === "notch") : false
    readonly property string barFill: bar ? (ShellState.barValue(bar.barId, "fill") || "solid") : "solid"
    readonly property string barBorder: bar ? (ShellState.barValue(bar.barId, "border") || "hairline") : "hairline"
    readonly property color panelFill: {
        const op = Number(ShellState.barValue(bar.barId, "opacity") ?? 0.92)
        return barFill === "glass"
            ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.86, op))
            : Theme.fill(barFill === "none" ? "solid" : barFill, op)
    }
    readonly property var hostBounds: {
        const _ = bar ? bar.width : 0
        const fallbackEdge = root.isBottom ? (root.height - (bar ? bar.barSurfaceH : 38)) : (bar ? bar.barSurfaceH : 38)
        if (currentItem && typeof currentItem.hostInfo === "function") {
            const h = currentItem.hostInfo()
            if (h) return { T: h.T, x1: h.x1, x2: h.x2 }
        }
        return { T: fallbackEdge, x1: 0, x2: root.width }
    }
    readonly property real barEdge: hostBounds.T
    readonly property bool hostCoversPanel: continuousBar || (hostBounds.x1 <= panel.x + 2 && hostBounds.x2 >= panel.x + panel.width - 2)
    readonly property real effOverlap: hostCoversPanel ? overlap : 0
    readonly property real maxR: M.flareRadius(flare, panel.y, panel.height, corner, barEdge, isBottom)
    readonly property var flares: M.sideFlares(flare, panel.x, panel.width, hostBounds.x1, hostBounds.x2, continuousBar, maxR)
    readonly property var outlineSvg: M.panelSvg(panel.x, panel.y, panel.width, panel.height, barEdge, effOverlap, flares.left, flares.right, corner, isBottom)

    function registerTrigger(name, item, host) {
        if (!name || !item) return
        const next = triggers.filter(t => t.item !== item)
        next.push({ name: name, item: item, host: host })
        triggers = next
    }
    function unregisterTrigger(item) {
        if (!item) return
        if (pending && pending.item === item) pending = null
        triggers = triggers.filter(t => t.item !== item)
    }
    function setBusy(key, on) {
        const k = key || "default"
        const next = Object.assign({}, _busySources)
        if (on) next[k] = true
        else delete next[k]
        _busySources = next
    }
    function pin() { if (open) pinned = true }
    function syncUiId() {
        const h = triggers.find(t => t.name === current && t.item === currentItem) || triggers.find(t => t.name === current)
        if (open && h && h.host && h.host.popupId) Ui.islandPopup = h.host.popupId
        else if (!open && Ui.islandPopup !== "" && triggers.some(t => t.host && Ui.islandPopup === t.host.popupId)) Ui.islandPopup = ""
    }

    function triggerAt(px) {
        for (let i = 0; i < triggers.length; i++) {
            const t = triggers[i]
            if (!t.item || !t.item.visible || t.item.width <= 0) continue
            const p = t.item.mapToItem(root, 0, 0)
            if (M.withinTrigger(p.x, t.item.width, px, 4)) return t
        }
        return null
    }
    function neutralGapContains(px, py) {
        if (!open) return false
        const h = hostBounds
        if (px < h.x1 || px > h.x2) return false
        return bar && typeof bar.anySlotAt === "function" ? !bar.anySlotAt(px, py) : triggerAt(px) === null
    }
    function inPanelZone(px, py) {
        if (!open && reveal <= 0) return false
        if (px < panel.x || px > panel.x + panel.width) return false
        return isBottom
            ? (py <= barEdge + 1 && py >= panel.y)
            : (py >= barEdge - 1 && py <= panel.y + panel.height)
    }
    function trackPointer(hovered, pos) {
        lastPointer = hovered ? pos : null
        if (!bar || bar.isRuler || Ui.editMode) return
        if (!hovered || !pos) { pending = null; return leave() }
        if (inPanelZone(pos.x, pos.y)) { pending = null; return stay() }
        const t = triggerAt(pos.x)
        if (!t) {
            pending = null
            if (neutralGapContains(pos.x, pos.y)) return stay()
            return leave()
        }
        if (!open || t.name === current) { pending = null; return show(t.name, t.item, t.host, false) }
        const cx = t.item.mapToItem(root, t.item.width / 2, 0).x
        if (M.isFarSwitch(open, pinned, t.name === current, cx, center, root.width)) { pending = null; return leave() }
        stay()
        if (!pinned && pending !== t) { pending = t; switchDelay.restart() }
    }
    function show(name, item, host, forceSwitch) {
        if (!name || !item || Ui.editMode) return
        if (bar.bentoView !== "") bar.bentoView = ""
        if (bar.drawerOpen) bar.drawerOpen = false
        const x = item.mapToItem(root, item.width / 2, 0).x
        if (M.shouldQueueShow(open, reveal, x, drawnCenter)) {
            queued = { name: name, item: item, host: host, forceSwitch: Boolean(forceSwitch) }
            return
        }
        queued = null
        closeTimer.stop()
        if (pinned && !forceSwitch && name !== current) return
        instant = !open
        center = x
        currentItem = item
        currentHost = host
        shownName = name
        current = name
        instant = false
        syncUiId()
    }
    function toggle(name, item, host, fromKeyboard) {
        if (!bar || Ui.editMode) return
        if (open && current === name) {
            if (!pinned && !fromKeyboard) { pinned = true; keyboardOpened = false; return }
            close()
            return
        }
        keyboardOpened = Boolean(fromKeyboard)
        pinned = true
        Ui.barKeys = ""
        show(name, item, host, true)
    }
    // Escape in the panel: close, and when the keyboard opened it, give the keys back to the bar on the opener (3un)
    function escapeFromKeyboard() {
        const back = keyboardOpened ? currentItem : null
        close()
        if (back) Ui.returnKeys(bar, back)
    }
    function leave() {
        queued = null
        if (open && !pinned && !busy && !closeTimer.running) closeTimer.start()
    }
    function stay() { closeTimer.stop() }
    function close() {
        queued = null
        pending = null
        switchDelay.stop()
        closeTimer.stop()
        pinned = false
        keyboardOpened = false
        current = ""
        syncUiId()
    }

    onBusyChanged: if (!busy && lastPointer !== null) trackPointer(true, lastPointer); else if (!busy) leave()
    onRevealChanged: {
        if (reveal === 0 && queued) {
            const q = queued
            queued = null
            show(q.name, q.item, q.host, q.forceSwitch)
        }
    }
    onPinnedChanged: if (open && pinned) Qt.callLater(() => panel.forceActiveFocus(keyboardOpened ? Qt.TabFocusReason : Qt.MouseFocusReason))
    onOpenChanged: {
        if (!open) syncUiId()
        revealAnim.stop()
        revealAnim.to = open ? 1 : 0
        revealAnim.duration = M.revealDuration(open, panel.height, Theme.motionSpeed, Theme.reducedMotion)
        revealAnim.easing.bezierCurve = open ? Theme.emphasizedDecel : Theme.emphasizedAccel
        if (revealAnim.duration <= 0) reveal = revealAnim.to
        else revealAnim.start()
        if (open && pinned) Qt.callLater(() => panel.forceActiveFocus(keyboardOpened ? Qt.TabFocusReason : Qt.MouseFocusReason))
    }

    Timer { id: switchDelay; interval: 140; onTriggered: if (root.pending) { const p = root.pending; root.pending = null; root.show(p.name, p.item, p.host, false) } }
    Timer { id: closeTimer; interval: M.closeDelayMs(root.current); onTriggered: if (!root.pinned && !root.busy) root.close() }
    NumberAnimation { id: revealAnim; target: root; property: "reveal"; easing.type: Easing.BezierSpline }
    Behavior on drawnCenter {
        enabled: root.reveal > 0 && !root.instant && !Theme.reducedMotion
        NumberAnimation { duration: Theme.animPanel; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emphasized }
    }

    Item {
        id: revealClip
        visible: root.reveal > 0
        x: 0
        width: root.width
        y: root.isBottom ? 0 : Math.max(0, root.barEdge - root.effOverlap)
        height: root.isBottom ? Math.min(root.height, root.barEdge + root.effOverlap) : Math.max(0, root.height - y)
        clip: true

        Item {
            id: stage
            x: 0; y: -revealClip.y
            width: root.width; height: root.height
            opacity: M.revealOpacity(root.reveal, Theme.motionStyle, Theme.reducedMotion)
            transform: Scale {
                origin.x: panel.x + panel.width / 2
                origin.y: root.barEdge
                xScale: M.revealScale(root.reveal, Theme.motionStyle, Theme.reducedMotion)
                yScale: xScale
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: root.panelFill
                    strokeWidth: -1
                    PathSvg { path: root.outlineSvg.fill }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.barBorder !== "none" ? Theme.hairline : "transparent"
                    strokeWidth: root.barBorder !== "none" ? Number(ShellState.barValue(root.bar.barId, "borderSize") ?? 1) : -1
                    PathSvg { path: root.outlineSvg.stroke }
                }
            }

            Item {
                id: panel
                focus: root.open && root.pinned
                Keys.onEscapePressed: event => { root.escapeFromKeyboard(); event.accepted = true }
                width: root.page ? root.page.implicitWidth : 0
                height: root.page ? root.page.implicitHeight : 0
                x: M.clampedCenterX(root.drawnCenter, width, root.width, root.flare, 6)
                y: root.isBottom
                    ? (root.barEdge - (Theme.motionStyle === "slide" ? root.reveal : 1) * height)
                    : (root.barEdge - (1 - (Theme.motionStyle === "slide" ? root.reveal : 1)) * height)
                clip: true

                PointHandler {
                    acceptedButtons: Qt.AllButtons
                    onActiveChanged: if (active && root.open) { root.pinned = true; panel.forceActiveFocus(Qt.MouseFocusReason) }
                }
                Behavior on width {
                    enabled: root.reveal > 0 && !root.instant && !Theme.reducedMotion
                    NumberAnimation { duration: Theme.animPanel; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emphasized }
                }
                Behavior on height {
                    enabled: root.reveal > 0 && !root.instant && !Theme.reducedMotion
                    NumberAnimation { duration: Theme.animPanel; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emphasized }
                }

                BarPopoutPage { id: timePage; name: "time"; popouts: root; maxBodyH: root.maxBodyH; bodyComponent: timeComp }
                BarPopoutPage { id: volumePage; name: "volume"; popouts: root; maxBodyH: root.maxBodyH; bodyComponent: volumeComp }
                BarPopoutPage { id: netPage; name: "net"; popouts: root; maxBodyH: root.maxBodyH; bodyComponent: netComp }
                BarPopoutPage { id: playerPage; name: "player"; popouts: root; maxBodyH: root.maxBodyH; bodyComponent: playerComp }
                BarPopoutPage { id: libraryPage; name: "library"; popouts: root; maxBodyH: root.maxBodyH; bodyComponent: libraryComp }
            }
        }
    }

    Component { id: timeComp; TimeBody { popouts: root; active: timePage.here; cockpit: root.cockpit } }
    Component { id: volumeComp; VolumeBody { popouts: root; active: volumePage.here; cockpit: root.cockpit } }
    Component { id: netComp; NetBody { popouts: root; active: netPage.here; cockpit: root.cockpit } }
    Component {
        id: playerComp
        PlayerBody { popouts: root; active: playerPage.here; cockpit: root.cockpit; moduleKey: root.currentItem ? root.currentItem.moduleKey : "" }
    }
    Component { id: libraryComp; LibraryBody { popouts: root; active: libraryPage.here; cockpit: root.cockpit } }
}
