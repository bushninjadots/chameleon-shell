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
    readonly property int overlap: 2
    readonly property bool isBottom: Boolean(bar && bar.isBottom)
    readonly property bool continuousBar: bar ? (bar.shape === "full" || bar.shape === "notch" || bar.shape === "pill" || bar.bezelMerged) : false
    readonly property int corner: Math.min(18, Math.max(4, Math.round(Number(ShellState.barValue(bar.barId, "cornerRadius")) || 8) + 4))
    readonly property bool slideReveal: Theme.motionStyle === "slide"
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

    readonly property var pageMap: ({ time: timePage, volume: volumePage, net: netPage, player: playerPage })
    readonly property Item page: pageMap[shownName] || null
    readonly property bool cockpit: bar ? ((ShellState.bar(bar.barId).shape || "") === "notch") : false
    readonly property string barFill: bar ? (ShellState.barValue(bar.barId, "fill") || "solid") : "solid"
    // one popup fill for stage + standalone IslandPopup (Theme.popupFill; Theme.fill until that lands)
    readonly property var fillSpec: Theme.barPopoutFill(bar, barEdge, currentHost)
    readonly property var line: Theme.barPopoutStroke(bar, currentHost)
    readonly property color panelFill: {
        const mode = barFill === "none" ? "solid" : barFill
        const op = Number(ShellState.barValue(bar.barId, "opacity") ?? 0.92)
        const _legacy = typeof Theme.popupFill === "function" ? Theme.popupFill(mode, op) : Theme.fill(mode, op)
        return fillSpec ? fillSpec.start : _legacy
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
    readonly property real mouthX1: panel.x - Math.max(0, flares.left)
    readonly property real mouthX2: panel.x + panel.width + Math.max(0, flares.right)
    readonly property var outlineSvg: M.panelSvg(panel.x, panel.y, panel.width, panel.height, barEdge, effOverlap, flares.left, flares.right, corner, isBottom, flares)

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
    // true while the pointer rests on a module that owns a popout here: hover-driven neighbours (notch morph, Herdr
    // drawer) yield to it, so one hover surface answers at a time
    property bool pointerOnTrigger: false
    function trackPointer(hovered, pos) {
        lastPointer = hovered ? pos : null
        pointerOnTrigger = Boolean(hovered && pos && !Ui.editMode && triggerAt(pos.x))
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
    // keyboard: a keyboard-opened panel focuses its first control; Tab / Shift+Tab cycle inside the pinned panel (3un)
    function inPanel(it) { for (let p = it; p; p = p.parent) if (p === panel) return true; return false }
    function focusables() {
        const out = []
        let it = panel
        for (let i = 0; i < 400; i++) {
            it = it.nextItemInFocusChain(true)
            if (!it || out.indexOf(it) >= 0) break
            if (it !== panel && inPanel(it) && it.visible && it.enabled) out.push(it)
        }
        return out
    }
    function focusPanel() {
        const first = open && keyboardOpened ? focusables()[0] : null
        if (first) first.forceActiveFocus(Qt.TabFocusReason)
        else if (open) panel.forceActiveFocus(keyboardOpened ? Qt.TabFocusReason : Qt.MouseFocusReason)
    }
    function focusStep(forward) {
        const list = focusables()
        if (!list.length) return panel.forceActiveFocus()
        const i = list.findIndex(x => x.activeFocus)
        const n = i < 0 ? (forward ? 0 : list.length - 1) : (i + (forward ? 1 : -1) + list.length) % list.length
        list[n].forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason)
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
    onPinnedChanged: if (open && pinned) Qt.callLater(root.focusPanel)
    onOpenChanged: {
        if (!open) syncUiId()
        revealAnim.stop()
        revealAnim.to = open ? 1 : 0
        revealAnim.duration = M.revealDuration(open, panel.height, Theme.motionSpeed, Theme.reducedMotion)
        revealAnim.easing.bezierCurve = open ? Theme.emphasizedDecel : Theme.emphasizedAccel
        if (revealAnim.duration <= 0) reveal = revealAnim.to
        else revealAnim.start()
        if (open && pinned) Qt.callLater(root.focusPanel)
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
        // slide: the panel stays put under the bar and this clip unrolls it from the bar edge, header first
        readonly property real clipEdge: root.isBottom ? Math.min(root.height, root.barEdge + root.effOverlap) : Math.max(0, root.barEdge - root.effOverlap)
        readonly property real unrolled: root.effOverlap + root.reveal * (panel.height + 2)
        y: root.isBottom ? (root.slideReveal ? Math.max(0, clipEdge - unrolled) : 0) : clipEdge
        height: root.isBottom ? clipEdge - y : (root.slideReveal ? Math.min(root.height - y, unrolled) : Math.max(0, root.height - y))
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
                LinearGradient { id: stageGrad; x1: 0; y1: root.barEdge; x2: 0; y2: root.isBottom ? panel.y : (panel.y + panel.height); GradientStop { position: 0; color: root.fillSpec.start } GradientStop { position: 1; color: root.fillSpec.end } }
                ShapePath { fillColor: root.fillSpec.gradient ? "transparent" : root.panelFill; fillGradient: root.fillSpec.gradient ? stageGrad : null; strokeWidth: -1; PathSvg { path: root.outlineSvg.fill } }
                ShapePath { fillColor: "transparent"; strokeColor: root.line.halo; strokeWidth: root.line.on ? root.line.width + 3 : -1; PathSvg { path: root.outlineSvg.stroke } }   // glow halo, under the line
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.line.color
                    strokeWidth: root.line.on ? root.line.width : -1
                    strokeStyle: root.line.dashed ? ShapePath.DashLine : ShapePath.SolidLine
                    PathSvg { path: root.outlineSvg.stroke }
                }
            }
            BarPopoutChrome { popouts: root; panel: panel; showRim: false }

            FocusScope {
                id: panel
                focus: root.open && root.pinned
                width: root.page ? root.page.implicitWidth : 0
                height: root.page ? root.page.implicitHeight : 0
                x: M.clampedCenterX(root.drawnCenter, width, root.width, root.flare, 6)
                y: root.isBottom ? root.barEdge - height : root.barEdge
                clip: true
                Keys.onEscapePressed: event => { root.escapeFromKeyboard(); event.accepted = true }
                // Qt moves Tab focus before Keys handlers see it, so trap with shortcuts (they run first)
                Shortcut { enabled: root.open && root.pinned && panel.activeFocus; sequences: ["Tab"]; onActivated: root.focusStep(true) }
                Shortcut { enabled: root.open && root.pinned && panel.activeFocus; sequences: ["Backtab", "Shift+Tab"]; onActivated: root.focusStep(false) }

                PointHandler {
                    acceptedButtons: Qt.AllButtons
                    onActiveChanged: if (active && root.open) { root.pinned = true; panel.forceActiveFocus(Qt.MouseFocusReason) }
                }
                Behavior on width { enabled: root.reveal > 0 && !root.instant && !Theme.reducedMotion; NumberAnimation { duration: Theme.animPanel; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emphasized } }
                Behavior on height { enabled: root.reveal > 0 && !root.instant && !Theme.reducedMotion; NumberAnimation { duration: Theme.animPanel; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emphasized } }

                BarPopoutPage { id: timePage; name: "time"; popouts: root; maxBodyH: root.maxBodyH; bodyComponent: timeComp }
                BarPopoutPage { id: volumePage; name: "volume"; popouts: root; maxBodyH: root.maxBodyH; bodyComponent: volumeComp }
                BarPopoutPage { id: netPage; name: "net"; popouts: root; maxBodyH: root.maxBodyH; bodyComponent: netComp }
                BarPopoutPage { id: playerPage; name: "player"; popouts: root; maxBodyH: root.maxBodyH; bodyComponent: playerComp }
            }
            BarPopoutChrome { popouts: root; panel: panel; showDots: false }
        }
    }

    // Seam: the bar's bottom hairline (and a notch dip) would cross the panel's top and read as a separate box cut off by
    // the bar. Above the bar, repaint the panel's own outline (fill + stroke + PrismRim) inside a thin band at the join.
    Item {
        id: seam
        parent: root.bar && root.bar.contentItem ? root.bar.contentItem : root
        z: 1000
        visible: root.reveal > 0 && root.hostCoversPanel && panel.width > 0
        readonly property real bw: root.line.on ? Math.max(1, root.line.width) : 0
        readonly property real dip: Math.min(9, Math.max(0, Number(root.bar ? root.bar.notchDepth : 0) || 0))
        width: root.width
        y: root.isBottom ? root.barEdge - dip : root.barEdge - bw - 1
        height: bw + 1 + dip
        clip: true
        opacity: stage.opacity
        Item {
            x: 0; y: -seam.y; width: root.width; height: root.height
            transform: Scale { origin.x: panel.x + panel.width / 2; origin.y: root.barEdge; xScale: M.revealScale(root.reveal, Theme.motionStyle, Theme.reducedMotion); yScale: xScale }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                LinearGradient { id: seamGrad; x1: 0; y1: root.barEdge; x2: 0; y2: root.isBottom ? panel.y : (panel.y + panel.height); GradientStop { position: 0; color: root.fillSpec.start } GradientStop { position: 1; color: root.fillSpec.end } }
                ShapePath { fillColor: root.fillSpec.gradient ? "transparent" : root.panelFill; fillGradient: root.fillSpec.gradient ? seamGrad : null; strokeWidth: -1; PathSvg { path: root.outlineSvg.fill } }
                ShapePath { fillColor: "transparent"; strokeColor: root.line.color; strokeWidth: seam.bw > 0 ? root.line.width : -1; strokeStyle: root.line.dashed ? ShapePath.DashLine : ShapePath.SolidLine; PathSvg { path: root.outlineSvg.stroke } }
            }
            BarPopoutChrome { popouts: root; panel: panel; showDots: false }
        }
    }

    Component { id: timeComp; TimeBody { popouts: root; active: timePage.here; cockpit: root.cockpit } }
    Component { id: volumeComp; VolumeBody { popouts: root; active: volumePage.here; cockpit: root.cockpit } }
    Component { id: netComp; NetBody { popouts: root; active: netPage.here; cockpit: root.cockpit } }
    Component {
        id: playerComp
        PlayerBody { popouts: root; active: playerPage.here; cockpit: root.cockpit; moduleKey: root.currentItem ? root.currentItem.moduleKey : "" }
    }
}
