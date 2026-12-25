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
    readonly property int overlap: 2; readonly property bool isBottom: Boolean(bar && bar.isBottom)
    readonly property bool continuousBar: bar ? (bar.shape === "full" || bar.shape === "notch" || bar.shape === "pill" || bar.shape === "cutout" || bar.bezelMerged) : false
    readonly property bool chamfered: Boolean(bar && bar.shape !== "pill" && Number(ShellState.barValue(bar.barId, "chamferSize")) > 0)
    readonly property int corner: !bar ? 12 : chamfered ? Math.min(18, Math.max(4, Number(ShellState.barValue(bar.barId, "chamferSize"))))
        : Math.min(18, Math.max(4, Math.round(Number(ShellState.barValue(bar.barId, "cornerRadius") ?? 8)) + 4))
    readonly property bool slideReveal: Theme.motionStyle === "slide"
    readonly property alias outlineSvg: grow.svg; readonly property alias panelItem: panel; readonly property alias growItem: grow   // Inkline
    readonly property real maxBodyH: Math.max(160, (bar && bar.screen ? bar.screen.height : 900) * 0.62 - 60)
    readonly property real maxPanelH: Math.max(120, (isBottom ? barEdge : height - barEdge) - flare - 6)
    // the bar's double-bevel inner line inset (AdaptiveContainer.bevelInset); 0 when the bar draws no inner line
    readonly property real barBevel: line.on && line.doubleBevel ? Math.max(1, line.width) + ((bar ? bar.barH : 34) < 32 ? 1.5 : 3.5) : 0
    // set only when the panel swallows a notch (M.notchSwallows): centred on it, at least as wide as its flat floor
    property real notchCx: NaN; property real notchW: 0; readonly property bool notchHosted: isFinite(notchCx)
    // one notch rule with Bento (M.notchJoinFor): a mouth touching a notch hangs from its floor; NotchMotionHost widens the notch to hold it
    readonly property var notchJoin: !detached && (open || reveal > 0) && panel.width > 0 ? M.notchJoinFor(bar, panel.x - flare, panel.x + panel.width + flare) : null
    function notchFor(item, force) {
        if (!bar || bar.shape !== "notch" || (!bar.single && !force) || !item) return null
        const bx = (Number(bar.inset) || 0) + (Number(bar.floatRim) || 0)
        const l = bar.motionNotchList || bar.notchList   // resting bays: the popout's own widening must not move its anchor
        return force ? M.centralNotch(l, bx, bar.width - 2 * bx) : M.notchAt(l, bx, bar.width - 2 * bx, item.mapToItem(root, item.width / 2, 0).x)
    }
    // A frameless bar, or a transparent one without a border, has no visible edge to join: its panels hang clear below it.
    readonly property bool detached: Boolean(bar && !bar.bezelMerged && (bar.shape === "frameless" || (!line.on && barFill === "none")))
    function withAlpha(s, a) { const f = c => Qt.rgba(c.r, c.g, c.b, Math.max(c.a, a)); return Object.assign({}, s, { start: f(s.start), end: f(s.end) }) }
    readonly property var panelSpec: detached && !fillSpec.custom ? withAlpha(fillSpec, 0.94) : fillSpec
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
    property var lastPointer: null; property int _hostRev: 0
    readonly property Item page: pages.pageFor(shownName)
    readonly property bool cockpit: bar ? (bar.shape !== undefined ? bar.shape : (ShellState.bar(bar.barId).shape || "")) === "notch" : false
    readonly property string barFill: bar ? (ShellState.barValue(bar.barId, "fill") || "solid") : "solid"
    // one popup fill for stage + standalone IslandPopup (Theme.popupFill; Theme.fill until that lands)
    // panels grow out of the bar's chassis, so they wear its own fill (a module's well opacity would differ)
    readonly property var fillSpec: Theme.barPopoutFill(bar, barEdge, currentItem)
    readonly property var line: Theme.barPopoutStroke(bar, currentItem); readonly property var swell: detached || reveal <= 0 ? null : Ui.panelSwell(bar, bar.screenOriginX || 0, Ui.swellRoom, Ui.swellRoom, reveal)
    readonly property real panelW: panel.width
    readonly property var hostBounds: {
        const _ = (bar ? bar.width : 0) + root._hostRev
        const fallbackEdge = root.isBottom ? (root.height - (bar ? bar.barSurfaceH : 38)) : (bar ? bar.barSurfaceH : 38)
        if (bar && bar.pillMode && bar.pillHost && bar.pillHost.visible) {
            bar.pillHost.x; bar.pillHost.width; const h = bar.pillHost.hostInfo()
            if (h) return { T: h.T, x1: h.x1, x2: h.x2, item: h.item || null }
        }
        if (currentItem && typeof currentItem.hostInfo === "function") {
            const h = currentItem.hostInfo()
            if (h) return { T: h.T, x1: h.x1, x2: h.x2, item: h.item || null }
        }
        return { T: fallbackEdge, x1: 0, x2: root.width }
    }
    readonly property real barEdge: (notchJoin ? notchJoin.T : hostBounds.T) + (detached ? (isBottom ? -4 : 4) : 0)
    readonly property real strokeHalf: line.on ? line.width / 2 : 0
    readonly property real edgeLine: isBottom ? (barEdge + strokeHalf) : (barEdge - strokeHalf)
    readonly property bool hostCoversPanel: !detached && (continuousBar || (hostBounds.x1 <= panel.x + 2 && hostBounds.x2 >= panel.x + panel.width - 2))
    readonly property real effOverlap: hostCoversPanel ? overlap : 0
    readonly property real maxR: M.flareRadius(flare, panel.y, panel.height, corner, edgeLine, isBottom)
    readonly property var flares: detached ? ({ detached: true, left: 0, right: 0 }) : sideFlares(panel.x, panel.width, maxR)
    function sideFlares(x, w, r) { return M.sideFlares(flare, x, w, hostBounds.x1 + (continuousBar ? 0 : strokeHalf), hostBounds.x2 - (continuousBar ? 0 : strokeHalf), continuousBar, r, hostCorner) }
    readonly property real hostCorner: hostBounds.item ? Math.min(hostBounds.item.height / 2, Math.max(hostBounds.item.effRadius || 0, hostBounds.item.effChamfer || 0)) : 0
    readonly property real clipReach: Math.max(effOverlap, M.shoulderRise(flares) > 0 ? M.shoulderRise(flares) + 1 : 0)
    readonly property real mouthX1: panel.x - Math.max(0, flares.left); readonly property real mouthX2: panel.x + panel.width + Math.max(0, flares.right)
    function overlapsBay(bx, bw) {
        if (!(reveal > 0.01 && panel.width > 0 && bw > 0)) return false
        return mouthX2 > bx + 2 && mouthX1 < bx + bw - 2
    }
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
    function isShown(item) {
        if (!item || item.width <= 0) return false
        if (item.effectiveVisible !== undefined) return Boolean(item.effectiveVisible)
        for (let p = item; p; p = p.parent) if (p.visible === false) return false
        return true
    }
    function triggerAt(px, py) {   // py optional: with it, the notch lip / bay below a module no longer counts as the module
        for (let i = 0; i < triggers.length; i++) {
            const t = triggers[i]
            if (!isShown(t.item)) continue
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
            ? (py <= hostBounds.T + 1 && py >= panel.y)
            : (py >= hostBounds.T - 1 && py <= panel.y + panel.height)
    }
    property bool pointerOnTrigger: false
    function trackPointer(hovered, pos) {
        lastPointer = hovered ? pos : null
        const raw = hovered && pos && !Ui.editMode ? triggerAt(pos.x, pos.y) : null
        pointerOnTrigger = Boolean(raw); if (raw && raw.name !== current) { const warm = pages.pageFor(raw.name); if (warm) warm.prepared = true }   // hover warms the page (click-only too)
        if (!bar || bar.isRuler || Ui.editMode) return
        if (panelHover.hovered || (hovered && pos && inPanelZone(pos.x, pos.y))) { pending = null; return stay() }
        if (!hovered || !pos) { pending = null; return leave() }
        const t = raw && raw.name !== "overview" && raw.name !== "games" && M.hoverOpens(notchFor(raw.item)) && !M.inPrism(raw.item) ? raw : null   // docked bay / prism / workspace overview / games: click only
        if (!t) {
            pending = null
            if (neutralGapContains(pos.x, pos.y)) return stay()
            return leave()
        }
        if (!open && (bar.bentoView !== "" || bar.herdrPinned)) return leave()   // what you opened on purpose beats a hover
        if (open && t.name === current && t.item === currentItem) { pending = null; return stay() }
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
        const notch = notchFor(item, name === "overview")
        const mx = item.mapToItem(root, item.width / 2, 0).x, pg = pages.pageFor(name), pw = pg ? pg.implicitWidth : 360
        const nf = notch && (name === "overview" || M.notchSwallows(notch, mx, pw, flare)) ? notch : null   // else: hang from the flat bottom
        const x = (bar && bar.pillMode && bar.pillHost && bar.pillHost.visible)
            ? (bar.pillHost.x + bar.pillHost.width / 2)
            : nf ? nf.cx : notch ? M.centerOnNotchFlat(notch, mx, pw, flare) : name === "overview" ? root.width / 2 : mx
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
        notchW = nf ? Math.max(0, nf.flatX2 - nf.flatX1 - 2 * flare - 8) : 0
        currentItem = item; _hostRev++
        shownName = name
        current = name
        instant = false
        syncUiId()
    }
    function toggle(name, item, host, fromKeyboard) {
        if (!bar || Ui.editMode) return
        pending = null; switchDelay.stop()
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
        const t = triggers.find(entry => entry.name === name && isShown(entry.item))
               || triggers.find(entry => entry.name === name)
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
    Timer { id: switchDelay; interval: 75; onTriggered: if (root.pending) { const p = root.pending; root.pending = null; root.show(p.name, p.item, p.host, false) } }
    Timer { id: closeTimer; interval: M.closeDelayMs(root.current); onTriggered: if (!root.pinned && !root.busy && !panelHover.hovered) root.close() }
    SpringTravel { id: revealAnim; target: root; property: "revealRaw"; velocityProperty: "revealV"; speed: Theme.motionSpeed * 0.78 }
    Behavior on drawnCenter {
        enabled: root.reveal > 0 && !root.instant && !Theme.reducedMotion
        NumberAnimation { duration: Theme.animMs(165); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emphasized }
    }
    CornerClaim { name: "popout"; active: root.open && !root.isBottom && panel.width > 0; screen: root.bar ? root.bar.screen : null; x1: (root.bar ? root.bar.screenOriginX || 0 : 0) + panel.x; x2: x1 + panel.width }
    Item {
        id: revealClip
        visible: root.reveal > 0
        x: 0
        width: root.width
        readonly property real clipEdge: root.detached ? root.hostBounds.T : root.isBottom ? Math.min(root.height, root.edgeLine + root.clipReach) : Math.max(0, root.edgeLine - root.clipReach)
        y: root.isBottom ? 0 : clipEdge
        height: root.isBottom ? clipEdge : Math.max(0, root.height - y)
        clip: true
        Item {
            id: stage
            x: 0; y: -revealClip.y
            width: root.width; height: root.height
            opacity: root.detached && root.slideReveal ? root.reveal : M.revealOpacity(root.reveal, Theme.motionStyle, Theme.reducedMotion)
            transform: [
                Translate { y: root.slideReveal && root.detached ? (root.isBottom ? 1 : -1) * (1 - root.reveal) * 4 : 0 },
                Scale {
                    origin.x: panel.x + panel.width / 2
                    origin.y: root.edgeLine
                    xScale: M.revealScale(root.revealRaw, Theme.motionStyle, Theme.reducedMotion)
                    yScale: xScale
                }
            ]
            BarPopoutOutline { popouts: root; grow: grow }
            BarPopoutChrome { popouts: root; panel: grow; showDots: false; showInk: false }
            PopoutGrowClip {
                box: grow; moving: grow.clipping; slide: grow.hidden
                BarPopoutChrome { popouts: root; panel: panel; showRim: false }

                FocusScope {
                    id: panel
                    focus: root.open && root.pinned
                    Accessible.role: Accessible.Pane
                    Accessible.name: root.page ? root.page.titleText : ""
                    width: root.page ? Math.max(root.page.implicitWidth, root.notchHosted ? root.notchW : 0) : 0
                    height: root.page ? root.page.implicitHeight : 0
                    readonly property real seat: M.clampedCenterX(root.drawnCenter, width, root.width, root.flare, 18 + root.barBevel)   // clear the bar's chamfered end and its inner line
                    x: root.detached || root.continuousBar || !root.hostBounds.item ? seat : M.flushWithHost(seat, width, root.hostBounds.x1, root.hostBounds.x2, root.hostCorner + root.flare)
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

                    BarPopoutPages { id: pages; host: root }
                }
                BarPopoutChrome { popouts: root; panel: panel; showDots: false; showRim: false }
            }
        }
    }
    PopoutGrow { id: grow; stage: root; panel: panel }
    Item { id: hitArea; x: panel.x; y: panel.y; width: panel.width; height: panel.height }
    BarPopoutSeam { id: seam; popouts: root; panel: grow; stageOpacity: stage.opacity }
}
