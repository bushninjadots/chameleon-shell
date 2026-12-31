pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import "BarPopoutMath.js" as M
import "PopoutIntent.js" as Intent
// BarPopoutStage — the one panel of a bar: it grows out of the bar's edge under a module, shows that module's page, and
// moves along when another module takes over. Modules sign up with registerTrigger; what the pointer means is decided in
// PopoutIntent.js, where the panel sits and what it looks like in BarPopoutMath.js. Top and bottom bars.
Item {
    id: root
    required property var bar
    property string current: ""
    property bool pinned: false; property bool keyboardOpened: false
    property var _busySources: ({})
    readonly property bool busy: Object.keys(_busySources).length > 0
    readonly property bool open: current !== ""
    // mask the panel's resting rect (hitArea, untransformed): a Region on the sliding panel froze mid-reveal and cut off its lower half
    readonly property Item hitbox: reveal > 0 ? hitArea : null
    readonly property int flare: chamfered ? Math.min(18, Math.max(6, Number(ShellState.barValue(bar.barId, "chamferSize")))) : 14
    readonly property int overlap: 2; readonly property bool isBottom: Boolean(bar && bar.isBottom)
    readonly property bool continuousBar: Boolean(bar) && (["full", "notch", "pill", "cutout"].includes(bar.shape) || Boolean(bar.bezelMerged))
    readonly property bool chamfered: Boolean(bar && bar.shape !== "pill" && Number(ShellState.barValue(bar.barId, "chamferSize")) > 0)
    // a cut look's panel under a notch or a wing: no shoulders, their slope runs straight into its sides, and larger cuts below
    readonly property string wing: hostBounds.wing
    readonly property var wingJoin: chamfered && wing !== "" && !detached && (open || reveal > 0) && panel.width > 0 ? M.wingJoinFor(bar, wing, panel.x, panel.x + panel.width) : null
    readonly property bool cutJoin: wingJoin !== null || (chamfered && !detached && panel.width > 0 && M.notchJoinFor(bar, panel.x, panel.x + panel.width) !== null)
    readonly property int corner: !bar ? 12 : cutJoin ? 18 : chamfered ? Math.min(18, Math.max(4, Number(ShellState.barValue(bar.barId, "chamferSize"))))
        : M.panelCorner(ShellState.barValue(bar.barId, "cornerRadius"))
    readonly property bool slideReveal: Theme.motionStyle === "slide"
    readonly property alias outlineSvg: grow.svg; readonly property alias panelItem: panel; readonly property alias growItem: grow; readonly property alias travelling: way.running   // Inkline
    readonly property real frameClear: bar && bar.bezelMerged ? Math.max(ShellState.bezelLeft, ShellState.bezelRight) + (Ui.swellRoom > 0 ? 16 : 8) : 0   // and the frame's side, which swells
    readonly property real maxBodyH: Math.max(160, (bar && bar.screen ? bar.screen.height : 900) * 0.62 - 60)
    readonly property real maxPanelH: Math.max(120, (isBottom ? barEdge : height - barEdge) - flare - 6)
    // the bar's double-bevel inner line inset (AdaptiveContainer.bevelInset); 0 when the bar draws no inner line
    readonly property real barBevel: line.on && line.doubleBevel ? Math.max(1, line.width) + ((bar ? bar.barH : 34) < 32 ? 1.5 : 3.5) : 0
    // set only when the panel swallows a notch (M.notchSwallows): centred on it, at least as wide as its flat floor
    property real notchCx: NaN; property real notchW: 0; readonly property bool notchHosted: isFinite(notchCx)
    // one notch rule with Bento (M.notchJoinFor): a mouth touching a notch hangs from its floor; NotchMotionHost widens the notch to hold it
    readonly property var notchJoin: !detached && (open || reveal > 0) && panel.width > 0 ? (cutJoin ? M.notchJoinFor(bar, panel.x, panel.x + panel.width, 0) : M.notchJoinFor(bar, panel.x - flare, panel.x + panel.width + flare)) : null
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
    property real drawnCenter: panel.x + panel.width / 2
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
    readonly property var fillSpec: Theme.barPopoutFill(bar, barEdge, currentItem)   // the bar's own fill: a module's well would differ
    readonly property var line: Theme.barPopoutStroke(bar, currentItem); readonly property var swell: detached || reveal <= 0 ? null : Ui.panelSwell(bar, bar.screenOriginX || 0, Ui.swellRoom, Ui.swellRoom, reveal)
    readonly property real panelW: panel.width
    readonly property var hostBounds: {     // { T: the edge panels hang from, x1, x2: the host's ends, item }
        void _hostRev; void bar?.width
        const pill = bar && bar.pillMode && bar.pillHost && bar.pillHost.visible ? bar.pillHost : null
        if (pill) { void pill.x; void pill.width }
        const h = pill && pill.hostInfo() || (typeof currentItem?.hostInfo === "function" ? currentItem.hostInfo() : null)
        const strip = bar ? bar.barSurfaceH : 38
        return h ? { T: h.T, x1: h.x1, x2: h.x2, item: h.item || null, wing: h.wing || "" } : { T: isBottom ? height - strip : strip, x1: 0, x2: width, wing: "" }
    }
    readonly property real barEdge: (notchJoin ? notchJoin.T : hostBounds.T) + (detached ? (isBottom ? -4 : 4) : 0)
    readonly property real strokeHalf: line.on ? line.width / 2 : 0
    readonly property real edgeLine: isBottom ? (barEdge + strokeHalf) : (barEdge - strokeHalf)
    // on its way over from another island, and not at this one yet: it hangs free, with round corners all round
    readonly property bool adrift: !detached && !continuousBar && way.running && (panel.x > hostBounds.x2 || panel.x + panel.width < hostBounds.x1)
    readonly property bool hostCoversPanel: !detached && (continuousBar || (hostBounds.x1 <= panel.x + 2 && hostBounds.x2 >= panel.x + panel.width - 2))
    readonly property real effOverlap: hostCoversPanel ? overlap : 0
    readonly property real maxR: M.flareRadius(flare, panel.y, panel.height, corner, edgeLine, isBottom)
    readonly property var flares: detached || adrift ? ({ detached: true, left: 0, right: 0 }) : sideFlares(panel.x, panel.width, maxR)
    function sideFlares(x, w, r) { return cutJoin ? ({ left: 0, right: 0 }) : M.sideFlares(flare, x, w, hostBounds.x1 + (continuousBar ? 0 : strokeHalf), hostBounds.x2 - (continuousBar ? 0 : strokeHalf), continuousBar, r, hostCorner) }
    readonly property real hostCorner: hostBounds.item ? Math.min(hostBounds.item.height / 2, Math.max(hostBounds.item.effRadius || 0, hostBounds.item.effChamfer || 0)) : 0
    readonly property real clipReach: Math.max(effOverlap, M.shoulderRise(flares) > 0 ? M.shoulderRise(flares) + 1 : 0)
    readonly property real mouthX1: panel.x - Math.max(0, flares.left); readonly property real mouthX2: panel.x + panel.width + Math.max(0, flares.right)
    function overlapsBay(bx, bw) { return reveal > 0.01 && panel.width > 0 && bw > 0 && mouthX2 > bx + 2 && mouthX1 < bx + bw - 2 }
    // ── who can open the panel ──
    function registerTrigger(name, item, host) {
        if (name && item) triggers = triggers.filter(t => t.item !== item).concat([{ name: name, item: item, host: host }])
    }
    function unregisterTrigger(item) {
        if (!item) return
        if (pending?.item === item) pending = null
        if (queued?.item === item) queued = null
        if (currentItem === item) close()
        triggers = triggers.filter(t => t.item !== item)
    }
    // something in the page is being dragged: the panel waits for it, wherever the pointer goes
    function setBusy(key, on) {
        const held = Object.assign({}, _busySources), k = key || "default"
        if (on) held[k] = true
        else delete held[k]
        _busySources = held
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
    // the module under x. With py, the bay below a module is not the module; the strip between it and the screen edge is
    function triggerAt(px, py) {
        return triggers.find(t => {
            if (!isShown(t.item)) return false
            const at = t.item.mapToItem(root, 0, 0)
            const past = py === undefined ? 0 : isBottom ? at.y - py : py - at.y - t.item.height
            return past <= 4 && Intent.over(at.x, t.item.width, px)
        }) || null
    }
    // on the host, between modules: nothing to open here, and no reason to close either
    function betweenModules(px, py) {
        if (px < hostBounds.x1 || px > hostBounds.x2 || !bar) return false
        return typeof bar.anySlotAt === "function" ? !bar.anySlotAt(px, py) : triggerAt(px) === null
    }
    // on the part of the panel that is out from under the bar
    function inPanelZone(px, py) {
        if (!(open || reveal > 0) || px < panel.x || px > panel.x + panel.width) return false
        return isBottom ? py >= panel.y && py <= hostBounds.T + 1 : py >= hostBounds.T - 1 && py <= panel.y + panel.height
    }
    property bool pointerOnTrigger: false
    // these open on a click only: the workspace overview, games, a bay full of modules, a face of the prism
    function opensOnHover(t) { return t.name !== "overview" && t.name !== "games" && M.hoverOpens(notchFor(t.item)) && !M.inPrism(t.item) }
    function middleOf(item) { return item.mapToItem(root, item.width / 2, 0).x }
    function trackPointer(hovered, pos) {
        const at = hovered && pos ? pos : null
        lastPointer = hovered ? pos : null
        const under = at && !Ui.editMode ? triggerAt(at.x, at.y) : null
        pointerOnTrigger = under !== null
        if (under && under.name !== current) { const warm = pages.pageFor(under.name); if (warm) warm.prepared = true }   // click-only ones too
        if (!bar || bar.isRuler || Ui.editMode) return
        const hit = under && opensOnHover(under) ? under : null
        const verdict = Intent.hover({
            onPanel: panelHover.hovered || (at !== null && inPanelZone(at.x, at.y)), onBar: at !== null, hit: hit !== null,
            between: at !== null && !hit && open && betweenModules(at.x, at.y), open: open, pinned: pinned,
            same: hit !== null && hit.name === current && hit.item === currentItem, page: hit !== null && hit.name === current,
            taken: bar.bentoView !== "" || Boolean(bar.herdrPinned)
        })
        if (verdict !== "next") pending = null
        else if (pending !== hit) { pending = hit; switchDelay.restart() }
        if (verdict === "show") show(hit.name, hit.item, hit.host, false)
        else if (verdict === "leave") leave()
        else stay()
    }

    // ── opening, moving, closing ──
    // Where the panel for a module hangs: { x: its middle, bay: the notch it swallows whole, or null }
    function anchorFor(name, item) {
        const wide = name === "overview", pill = bar && bar.pillMode && bar.pillHost && bar.pillHost.visible ? bar.pillHost : null, notch = notchFor(item, wide), under = middleOf(item), pg = pages.pageFor(name)
        const w = pg ? pg.implicitWidth : 360, bay = notch && (wide || M.notchSwallows(notch, under, w, flare)) ? notch : null
        return { bay: bay, x: pill ? wide ? root.width / 2 : M.centerOnPill(root.width / 2, pill.idleW, bar.barH, under, w, flare) : bay ? bay.cx : notch ? M.centerOnNotchFlat(notch, under, w, flare) : wide ? root.width / 2 : under }
    }
    // forced: a click or a key asked for it. That beats a pinned panel, and a hover never replaces it while it waits.
    function show(name, item, host, forced) {
        if (!name || !item || Ui.editMode) return
        if (bar.bentoView !== "" && !(bar.bentoPanel && bar.bentoPanel.closing)) bar.toggleBento(bar.bentoView)   // once: a second toggle would cancel the close
        if (!forced && queued?.forceSwitch) return
        const spot = anchorFor(name, item)
        if (Intent.finishFirst(open, reveal, drawnCenter, spot.x)) {
            queued = { name: name, item: item, host: host, forceSwitch: Boolean(forced) }
            return
        }
        queued = null
        closeTimer.stop()
        if (pinned && !forced && name !== current) {
            if (!open) pinned = false      // never pinned with nothing open
            return
        }
        instant = !open && reveal === 0    // a panel that was closed starts at its place, it does not glide there
        center = spot.x
        notchCx = spot.bay ? spot.bay.cx : NaN
        notchW = spot.bay ? Math.max(0, spot.bay.flatX2 - spot.bay.flatX1 - 2 * flare - 8) : 0
        currentItem = item; _hostRev++
        shownName = name
        current = name
        instant = false
        syncUiId()
    }
    // A click pins what a hover opened, and closes what is pinned. The overview has no pinned state for the mouse.
    function toggle(name, item, host, fromKeyboard) {
        if (!bar || Ui.editMode) return
        const byKey = Boolean(fromKeyboard), overview = name === "overview"
        pending = null; switchDelay.stop()
        if (open && current === name) {
            if (pinned || byKey || overview) return close()
            keyboardOpened = false
            pinned = true
            return
        }
        keyboardOpened = byKey
        pinned = byKey || !overview
        Ui.barKeys = ""
        show(name, item, host, true)
    }
    function toggleNamed(name, fromKeyboard) {
        const all = triggers.filter(t => t.name === name), t = all.find(entry => isShown(entry.item)) || all[0]
        if (t) toggle(name, t.item, t.host, fromKeyboard)
    }
    // keyboard: a keyboard-opened panel focuses its first control; Tab / Shift+Tab cycle inside the pinned panel (3un)
    function inPanel(it) { for (let p = it; p; p = p.parent) if (p === panel) return true; return false }
    function focusables() {      // in Tab order; the chain runs through the whole window and round again
        const out = []
        for (let it = panel.nextItemInFocusChain(true), n = 0; it && n < 400 && !out.includes(it); it = it.nextItemInFocusChain(true), n++)
            if (it !== panel && inPanel(it) && it.visible && it.enabled) out.push(it)
        return out
    }
    function focusPanel() {
        if (!open || inPanel(panel.Window.window ? panel.Window.window.activeFocusItem : null)) return
        const first = keyboardOpened ? focusables()[0] : null
        if (first || keyboardOpened) (first || panel).forceActiveFocus(Qt.TabFocusReason)
        else panel.forceActiveFocus(Qt.MouseFocusReason)
    }
    function focusStep(forward) {   // round and round inside the panel
        const all = focusables(), at = all.findIndex(c => c.activeFocus), last = all.length - 1
        if (last < 0) return panel.forceActiveFocus()
        const next = forward ? (at === last ? 0 : at + 1) : (at <= 0 ? last : at - 1)
        all[next].forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason)
    }
    // Escape in the panel: close, and when the keyboard opened it, give the keys back to the bar on the opener (3un)
    function escapeFromKeyboard() {
        const back = keyboardOpened ? currentItem : null
        close()
        if (back) Ui.returnKeys(bar, back)
    }
    function stay() { closeTimer.stop() }
    function leave() {
        if (pinned || panelHover.hovered) return
        queued = null
        if (open && !busy && !closeTimer.running) closeTimer.start()
    }
    function close() {
        switchDelay.stop(); closeTimer.stop()
        pending = null; queued = null
        pinned = false; keyboardOpened = false
        current = ""
        syncUiId()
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
    Timer { id: switchDelay; interval: 45; onTriggered: if (root.pending) { const p = root.pending; root.pending = null; root.show(p.name, p.item, p.host, false) } }
    Timer { id: closeTimer; interval: Intent.graceMs(root.current); onTriggered: if (!root.pinned && !root.busy && !panelHover.hovered) root.close() }
    SpringTravel { id: revealAnim; target: root; property: "revealRaw"; velocityProperty: "revealV"; speed: Theme.motionSpeed * 0.78 }
    PopoutTravel { id: way; stage: root; toX: panel.restX; toW: panel.restW; toH: root.page ? root.page.implicitHeight : 0 }
    CornerClaim { name: "popout"; low: root.isBottom; active: root.open && panel.width > 0; screen: root.bar ? root.bar.screen : null; x1: (root.bar ? root.bar.screenOriginX || 0 : 0) + panel.x; x2: x1 + panel.width }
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
                    // where it belongs (rest) and where it is on its way from island to island (PopoutTravel); a page keeps its own size
                    readonly property real restW: root.page ? Math.max(root.page.implicitWidth, root.notchHosted ? root.notchW : 0) : 0
                    width: way.w; height: way.h; x: way.x
                    readonly property real seat: M.clampedCenterX(root.center, restW, root.width, root.flare, 18 + root.barBevel + root.frameClear)   // clear the bar's chamfered end and its inner line
                    readonly property real restX: root.wing === "center" && root.chamfered ? Math.round(root.bar.wingBoxes.center.x + (root.bar.wingBoxes.center.width - restW) / 2) : root.detached || root.continuousBar || !root.hostBounds.item || root.wing !== "" ? seat : M.flushWithHost(seat, restW, root.hostBounds.x1, root.hostBounds.x2, root.hostCorner + root.flare)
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
                    BarPopoutPages { id: pages; host: root }
                }
                BarPopoutChrome { popouts: root; panel: panel; showDots: false; showRim: false }
            }
        }
    }
    PopoutGrow { id: grow; stage: root; panel: panel; travelling: way.running }
    Item { x: grow.x; y: grow.y; width: grow.width; height: grow.height; opacity: stage.opacity; ShadowCaster { part: "popups"; on: root.reveal > 0 && parent.height > 8; radius: root.cutJoin ? 0 : grow.corner; chamfer: root.cutJoin ? grow.corner : 0 } }
    Item { id: hitArea; x: panel.x; y: panel.y; width: panel.width; height: panel.height }
    BarPopoutSeam { id: seam; popouts: root; panel: grow; stageOpacity: stage.opacity }
}
