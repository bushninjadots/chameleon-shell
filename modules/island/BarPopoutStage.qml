pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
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
    // mask the panel's resting rect (hitArea, untransformed): a Region on the sliding panel froze mid-reveal and cut off its lower half
    readonly property Item hitbox: reveal > 0 ? hitArea : null
    readonly property int flare: chamfered ? Math.max(6, corner) : 14
    readonly property int overlap: 2
    readonly property bool isBottom: Boolean(bar && bar.isBottom)
    readonly property bool continuousBar: bar ? (bar.shape === "full" || bar.shape === "notch" || bar.shape === "pill" || bar.bezelMerged) : false
    readonly property bool chamfered: Boolean(bar && bar.shape !== "pill" && Number(ShellState.barValue(bar.barId, "chamferSize")) > 0)
    readonly property int corner: !bar ? 12 : chamfered ? Math.min(18, Math.max(4, Number(ShellState.barValue(bar.barId, "chamferSize"))))
        : Math.min(18, Math.max(4, Math.round(Number(ShellState.barValue(bar.barId, "cornerRadius") ?? 8)) + 4))
    readonly property bool slideReveal: Theme.motionStyle === "slide"
    readonly property real maxBodyH: Math.max(160, (bar && bar.screen ? bar.screen.height : 900) * 0.62 - 60)
    readonly property real maxPanelH: Math.max(120, (isBottom ? barEdge : height - barEdge) - flare - 6)
    // the bar's double-bevel inner line inset (AdaptiveContainer.bevelInset); 0 when the bar draws no inner line
    readonly property real barBevel: line.on && line.doubleBevel ? Math.max(1, line.width) + ((bar ? bar.barH : 34) < 32 ? 1.5 : 3.5) : 0
    // a module sitting inside a notch hangs its panel centred on the notch, wide enough to swallow it, so the notch's
    // slopes and flat bottom stay inside the mouth (the seam repaints over them) instead of cutting the panel's top
    property real notchCx: NaN
    property real notchW: 0
    readonly property bool notchHosted: isFinite(notchCx)
    function notchFor(item, force) {
        if (!bar || bar.shape !== "notch" || (!bar.single && !force) || !item) return null
        const bx = (Number(bar.inset) || 0) + (Number(bar.floatRim) || 0)
        if (force) return M.centralNotch(bar.notchList, bx, bar.width - 2 * bx)
        return M.notchAt(bar.notchList, bx, bar.width - 2 * bx, item.mapToItem(root, item.width / 2, 0).x)
    }
    // panel fill: the bar's finish with a legibility floor (window text must not read through the panel), and a
    // near-opaque copy for the seam so the bar's lines under the mouth do not ghost through
    function withAlpha(s, a) { const f = c => Qt.rgba(c.r, c.g, c.b, Math.max(c.a, a)); return { gradient: Boolean(s.gradient), start: f(s.start), end: f(s.end) } }
    readonly property var panelSpec: fillSpec   // exactly the bar's finish
    readonly property var seamSpec: withAlpha(fillSpec, 0.97)
    property string shownName: ""
    property bool instant: false
    property real center: 0
    property real drawnCenter: center
    property real revealRaw: 0        // spring progress (SpringTravel); may pass 1 on lively styles
    property real revealV: 0
    readonly property real reveal: Math.max(0, Math.min(1, revealRaw))
    property var triggers: []        // [{ name, item, host }]
    property var pending: null
    property var queued: null
    property Item currentItem: null
    property var currentHost: null
    property var lastPointer: null
    readonly property var pageMap: ({ time: timePage, volume: volumePage, net: netPage, player: playerPage, overview: overviewPage, battery: batteryPage })
    readonly property Item page: pageMap[shownName] || null
    readonly property bool cockpit: bar ? (bar.shape !== undefined ? bar.shape : (ShellState.bar(bar.barId).shape || "")) === "notch" : false
    readonly property string barFill: bar ? (ShellState.barValue(bar.barId, "fill") || "solid") : "solid"
    // one popup fill for stage + standalone IslandPopup (Theme.popupFill; Theme.fill until that lands)
    // panels grow out of the bar's chassis, so they wear its own fill (a module's well opacity would differ)
    readonly property var fillSpec: bar && bar.chassis && bar.chassis.fillMode !== "gradient" && bar.chassis.fillMode !== "none"
        ? ({ gradient: false, start: bar.chassis.fillColor, end: bar.chassis.fillColor }) : Theme.barPopoutFill(bar, barEdge, currentItem)
    readonly property var line: Theme.barPopoutStroke(bar, currentItem)
    readonly property color panelFill: {
        const mode = barFill === "none" ? "solid" : barFill
        const op = Number(ShellState.barValue(bar ? bar.barId : "top", "opacity") ?? 0.92)
        const _legacy = typeof Theme.popupFill === "function" ? Theme.popupFill(mode, op) : Theme.fill(mode, op)
        return fillSpec ? fillSpec.start : _legacy
    }
    readonly property real panelW: panel.width
    readonly property var hostBounds: {
        const _ = bar ? bar.width : 0
        const fallbackEdge = root.isBottom ? (root.height - (bar ? bar.barSurfaceH : 38)) : (bar ? bar.barSurfaceH : 38)
        if (bar && bar.pillMode && bar.pillHost && bar.pillHost.visible) {
            const h = bar.pillHost.hostInfo()
            if (h) return { T: h.T, x1: h.x1, x2: h.x2, item: h.item || null }
        }
        if (currentItem && typeof currentItem.hostInfo === "function") {
            const h = currentItem.hostInfo()
            if (h) return { T: h.T, x1: h.x1, x2: h.x2, item: h.item || null }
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
    function overlapsBay(bx, bw) {
        if (!(reveal > 0.01 && panel.width > 0 && bw > 0)) return false
        return mouthX2 > bx + 2 && mouthX1 < bx + bw - 2
    }
    readonly property var outlineSvg: M.panelSvg(panel.x, panel.y, panel.width, panel.height, barEdge, effOverlap, flares.left, flares.right, corner, isBottom, flares, chamfered)

    function registerTrigger(name, item, host) {
        if (!name || !item) return
        const next = triggers.filter(t => t.item !== item)
        next.push({ name: name, item: item, host: host })
        triggers = next
    }
    function unregisterTrigger(item) {
        if (!item) return
        if (pending && pending.item === item) pending = null
        if (queued && queued.item === item) queued = null
        if (currentItem === item) close()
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
    function ownsId(id) { return id !== "" && triggers.some(t => t.host && t.host.popupId === id) }
    function syncUiId() {
        const h = triggers.find(t => t.name === current && t.item === currentItem) || triggers.find(t => t.name === current)
        // claim the shared id (it also suppresses the OSD while a panel shows), but a hover never takes it from a popup
        // that was opened on purpose elsewhere (side rail, corner dock, another bar)
        if (open && h && h.host && h.host.popupId) {
            if (pinned || Ui.islandPopup === "" || ownsId(Ui.islandPopup)) Ui.islandPopup = h.host.popupId
        } else if (!open && ownsId(Ui.islandPopup)) Ui.islandPopup = ""
    }
    function triggerAt(px, py) {   // py optional: with it, the notch lip / bay below a module no longer counts as the module
        for (let i = 0; i < triggers.length; i++) {
            const t = triggers[i]
            if (!t.item || !t.item.visible || t.item.width <= 0) continue
            const p = t.item.mapToItem(root, 0, 0)
            if (py !== undefined && (isBottom ? py < p.y - 4 : py > p.y + t.item.height + 4)) continue   // bay side only; the screen edge still counts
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
        const raw = hovered && pos && !Ui.editMode ? triggerAt(pos.x, pos.y) : null
        pointerOnTrigger = Boolean(raw); if (raw && pageMap[raw.name]) pageMap[raw.name].prepared = true   // hover warms the page (click-only too)
        if (!bar || bar.isRuler || Ui.editMode) return
        if (panelHover.hovered || (hovered && pos && inPanelZone(pos.x, pos.y))) { pending = null; return stay() }
        if (!hovered || !pos) { pending = null; return leave() }
        const t = ((h) => h && M.hoverOpens(notchFor(h.item)) ? h : null)(triggerAt(pos.x, pos.y))   // over a docked bay: click only
        if (!t) {
            pending = null
            if (neutralGapContains(pos.x, pos.y)) return stay()
            return leave()
        }
        if (!open && (bar.bentoView !== "" || bar.herdrPinned)) return leave()   // what you opened on purpose beats a hover
        if (!open || t.name === current) { pending = null; return show(t.name, t.item, t.host, false) }
        const cx = t.item.mapToItem(root, t.item.width / 2, 0).x
        if (M.isFarSwitch(open, pinned, t.name === current, cx, center, root.width)) { pending = null; return leave() }
        stay()
        if (!pinned && pending !== t) { pending = t; switchDelay.restart() }
    }
    function show(name, item, host, forceSwitch) {
        if (!name || !item || Ui.editMode) return
        if (bar.bentoView !== "" && !(bar.bentoPanel && bar.bentoPanel.closing)) bar.toggleBento(bar.bentoView)   // animated close, once (a 2nd toggle would cancel it)
        if (!forceSwitch && queued && queued.forceSwitch) return                     // a pending click wins over hover
        const nf = notchFor(item, name === "overview")
        const x = (bar && bar.pillMode && bar.pillHost && bar.pillHost.visible)
            ? (bar.pillHost.x + bar.pillHost.width / 2)
            : nf ? nf.cx : name === "overview" ? root.width / 2 : item.mapToItem(root, item.width / 2, 0).x
        if (M.shouldQueueShow(open, reveal, x, drawnCenter)) {
            queued = { name: name, item: item, host: host, forceSwitch: Boolean(forceSwitch) }
            return
        }
        queued = null
        closeTimer.stop()
        if (pinned && !forceSwitch && name !== current) { if (!open) pinned = false; return }   // never pinned with nothing open
        instant = !open
        center = x
        notchCx = nf ? nf.cx : NaN
        notchW = nf ? nf.w : 0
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
            if (name === "overview" && !fromKeyboard) { close(); return }
            if (!pinned && !fromKeyboard) { pinned = true; keyboardOpened = false; return }
            close()
            return
        }
        keyboardOpened = Boolean(fromKeyboard)
        pinned = name !== "overview" || Boolean(fromKeyboard)
        Ui.barKeys = ""
        show(name, item, host, true)
    }
    function toggleNamed(name, fromKeyboard) {
        const t = triggers.find(entry => entry.name === name)
        if (t) toggle(name, t.item, t.host, Boolean(fromKeyboard))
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
        if (inPanel(panel.Window.window ? panel.Window.window.activeFocusItem : null)) return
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
    function leave() { if (pinned || panelHover.hovered) return; queued = null; if (open && !busy && !closeTimer.running) closeTimer.start() }
    function stay() { closeTimer.stop() }
    function close() {
        queued = null; pending = null; switchDelay.stop(); closeTimer.stop()
        pinned = false; keyboardOpened = false; current = ""; syncUiId()
    }
    onBusyChanged: if (!busy && lastPointer !== null) trackPointer(true, lastPointer); else if (!busy) leave()
    onRevealChanged: {
        if (reveal === 0 && queued) { const q = queued; queued = null; show(q.name, q.item, q.host, q.forceSwitch) }
        else if (reveal === 0 && !open && pinned) pinned = false
    }
    onPinnedChanged: if (open && pinned) { syncUiId(); Qt.callLater(root.focusPanel) }
    Connections {   // one popup at a time: something opened on purpose elsewhere closes this panel
        target: Ui
        function onIslandPopupChanged() { if (root.open && Ui.islandPopup !== "" && !root.ownsId(Ui.islandPopup)) root.close() }
    }
    onOpenChanged: {
        if (!open) syncUiId()
        revealAnim.go(open ? 1 : 0)   // a spring: turning round mid-way carries on from where and how fast it is
        if (open && pinned) Qt.callLater(root.focusPanel)
    }
    Timer { id: switchDelay; interval: 140; onTriggered: if (root.pending) { const p = root.pending; root.pending = null; root.show(p.name, p.item, p.host, false) } }
    Timer { id: closeTimer; interval: M.closeDelayMs(root.current); onTriggered: if (!root.pinned && !root.busy && !panelHover.hovered) root.close() }
    SpringTravel { id: revealAnim; target: root; property: "revealRaw"; velocityProperty: "revealV" }
    Behavior on drawnCenter {
        enabled: root.reveal > 0 && !root.instant && !Theme.reducedMotion
        NumberAnimation { duration: Theme.animPanel; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emphasized }
    }
    Item {
        id: revealClip
        visible: root.reveal > 0
        x: 0
        width: root.width
        // nothing shows past the bar edge: slide pushes the whole panel out from behind the bar, corners whole
        readonly property real clipEdge: root.isBottom ? Math.min(root.height, root.barEdge + root.effOverlap) : Math.max(0, root.barEdge - root.effOverlap)
        y: root.isBottom ? 0 : clipEdge
        height: root.isBottom ? clipEdge : Math.max(0, root.height - y)
        clip: true

        Item {
            id: stage
            x: 0; y: -revealClip.y
            width: root.width; height: root.height
            opacity: M.revealOpacity(root.reveal, Theme.motionStyle, Theme.reducedMotion)
            transform: [
                Translate { y: root.slideReveal ? (root.isBottom ? 1 : -1) * (1 - root.reveal) * (panel.height + root.flare + root.effOverlap + 2) : 0 },
                Scale {
                    origin.x: panel.x + panel.width / 2
                    origin.y: root.barEdge
                    xScale: M.revealScale(root.revealRaw, Theme.motionStyle, Theme.reducedMotion)
                    yScale: xScale
                }
            ]

            PopoutOutline {   // shared popout finish (fill, glow, double-bevel, line)
                anchors.fill: parent
                line: root.line; fillSpec: root.panelSpec; solidFill: root.panelSpec.start
                fillPath: root.outlineSvg.fill
                strokePath: root.outlineSvg.stroke
                innerX1: panel.x; innerX2: panel.x + panel.width; innerStepL: root.flares.leftShoulder ? root.flares.leftShoulder.hx - root.flares.leftShoulder.s : NaN; innerStepR: root.flares.rightShoulder ? root.flares.rightShoulder.hx + root.flares.rightShoulder.s : NaN
                innerNear: root.barEdge; innerFar: root.isBottom ? panel.y : panel.y + panel.height
                innerCorner: root.corner; innerChamfer: root.chamfered; innerInset: root.barBevel
                gradTop: root.barEdge; gradBottom: root.isBottom ? panel.y : (panel.y + panel.height)
            }
            BarPopoutChrome { popouts: root; panel: panel; showRim: false }

            FocusScope {
                id: panel
                focus: root.open && root.pinned
                width: root.page ? Math.max(root.page.implicitWidth, root.notchHosted ? root.notchW + 2 * root.flare : 0) : 0
                height: root.page ? root.page.implicitHeight : 0
                x: M.clampedCenterX(root.drawnCenter, width, root.width, root.flare, 18 + root.barBevel)   // clear the bar's chamfered end and its inner line
                y: root.isBottom ? root.barEdge - height : root.barEdge
                clip: true
                Keys.onEscapePressed: event => { root.escapeFromKeyboard(); event.accepted = true }
                // Qt moves Tab focus before Keys handlers see it, so trap with shortcuts (they run first)
                Shortcut { enabled: root.open && root.pinned && panel.activeFocus; sequences: ["Tab"]; onActivated: root.focusStep(true) }
                Shortcut { enabled: root.open && root.pinned && panel.activeFocus; sequences: ["Backtab", "Shift+Tab"]; onActivated: root.focusStep(false) }
                HoverHandler {
                    id: panelHover
                    enabled: root.open && root.reveal > 0
                    blocking: false
                    onHoveredChanged: if (hovered) { root.pending = null; root.stay() }
                                      else Qt.callLater(() => { if (root.open) root.trackPointer(root.lastPointer !== null, root.lastPointer) })
                }
                PointHandler {
                    acceptedButtons: Qt.AllButtons
                    onActiveChanged: if (active && root.open) { root.pinned = true; panel.forceActiveFocus(Qt.MouseFocusReason) }
                }
                // Size snaps when a page swaps: animating width/height re-lays out the whole body and the
                // outline/seam geometry every frame. The reveal transform above carries the motion instead.

                BarPopoutPage { id: timePage; name: "time"; popouts: root; maxBodyH: root.maxBodyH; maxPanelH: root.maxPanelH; bodyComponent: timeComp }
                BarPopoutPage { id: volumePage; name: "volume"; popouts: root; maxBodyH: root.maxBodyH; maxPanelH: root.maxPanelH; bodyComponent: volumeComp }
                BarPopoutPage { id: netPage; name: "net"; popouts: root; maxBodyH: root.maxBodyH; maxPanelH: root.maxPanelH; bodyComponent: netComp }
                BarPopoutPage { id: playerPage; name: "player"; popouts: root; maxBodyH: root.maxBodyH; maxPanelH: root.maxPanelH; bodyComponent: playerComp }
                BarPopoutPage { id: overviewPage; name: "overview"; popouts: root; maxBodyH: root.maxBodyH; maxPanelH: root.maxPanelH; bodyComponent: overviewComp }
                BarPopoutPage { id: batteryPage; name: "battery"; popouts: root; maxBodyH: root.maxBodyH; maxPanelH: root.maxPanelH; bodyComponent: batteryComp }
            }
            BarPopoutChrome { popouts: root; panel: panel; showDots: false }
        }
    }
    Item { id: hitArea; x: panel.x; y: panel.y; width: panel.width; height: panel.height }
    BarPopoutSeam { id: seam; popouts: root; panel: panel; stageOpacity: stage.opacity }
    Component { id: timeComp; TimeBody { popouts: root; active: timePage.here; cockpit: root.cockpit } }
    Component { id: volumeComp; VolumeBody { popouts: root; active: volumePage.here; cockpit: root.cockpit } }
    Component { id: netComp; NetBody { popouts: root; active: netPage.here; cockpit: root.cockpit } }
    Component {
        id: playerComp
        PlayerBody { popouts: root; active: playerPage.here; cockpit: root.cockpit; moduleKey: root.currentItem ? root.currentItem.moduleKey : "" }
    }
    Component { id: overviewComp; OverviewBody { popouts: root; active: overviewPage.here; cockpit: root.cockpit; module: root.currentItem; keyboardOpened: root.keyboardOpened } }
    Component { id: batteryComp; BatteryBody { popouts: root; active: batteryPage.here; cockpit: root.cockpit } }
}
