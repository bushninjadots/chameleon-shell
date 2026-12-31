pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.island
import "bento/BentoLogic.js" as BentoLogic
import "bento/ControlCenterLayout.js" as LayoutMath
import "herdr/HerdrGeom.js" as Geom
import "island/BarPopoutMath.js" as M

// BentoControlCenter — center-notch morphed PopupWindow hosting BentoSlab (3-Bay Cockpit Slab).
PopupWindow {
    id: pop
    required property var bar
    property bool keyboardOpened: false

    readonly property string view: pop.bar.bentoView
    readonly property bool parked: view === ""                  // closed but kept built (BentoPark)
    readonly property bool opensUp: pop.bar.isBottom
    readonly property bool isRail: Boolean(pop.bar && pop.bar.vertical)
    readonly property bool isCorner: Boolean(pop.bar && pop.bar.isCorner)
    readonly property real hostSpanW: (isRail || isCorner) ? (pop.bar.screen ? pop.bar.screen.width : 1920) : pop.bar.width
    readonly property bool cockpit: (pop.bar.shape !== undefined ? pop.bar.shape : (ShellState.bar(pop.bar.barId).shape || "")) === "notch"
    readonly property var slabSize: LayoutMath.clampSlabWidth(pop.hostSpanW)
    readonly property bool twoCol: pop.slabSize.twoCol
    readonly property real panelW: pop.slabSize.panelW
    readonly property real maxH: Math.min(760, Math.max(110,
        (pop.bar.screen?.height ?? 1080) - (grow.bloom ? grow.bloom.row.h + 60 : isRail ? 24 : ((pop.bar.barSurfaceH !== undefined ? pop.bar.barSurfaceH : pop.bar.height) + pop.topPad + pop.gap + 12))))
    readonly property bool inTabs: (pop.bar.frameMode || "") === "tabs"
    readonly property bool centerAnchored: !pop.opensUp && !isRail && !isCorner && !pop.inTabs && pop.cockpit && Math.abs(pop.bar.bentoAnchorX - pop.bar.width / 2) < Math.max(140, pop.midNotch / 2)
    readonly property real midNotch: (pop.bar.motionNotchList || []).reduce((w, n) => Math.abs(Number(n.pos) - 0.5) < 0.02 ? Math.max(w, Number(n.width) || 0) : w, 0)     // it opens in the middle of a middle notch
    readonly property var host: pop.bar.bentoHost || null
    readonly property bool detached: Boolean(!isRail && !isCorner && pop.bar.popouts?.detached)
    readonly property bool morph: !pop.detached && !pop.opensUp && !isRail && !isCorner && pop.host !== null
    readonly property bool continuousHost: Boolean(pop.morph && !pop.inTabs && pop.host.kind !== "notch" && pop.host.kind !== "frameless"
        && (pop.bar.shape === "full" || pop.bar.shape === "notch" || pop.bar.shape === "pill" || pop.bar.shape === "cutout" || pop.bar.bezelMerged))
    readonly property real contPad: (pop.bar.bezelMerged || pop.bar.attach === "flush") ? 0 : pop.bar.inset
    // a cut look's panel under a notch or a wing: no shoulders, the slope runs straight into its sides, and larger cuts below
    readonly property real restX: (pop.host && pop.host.wing === "center" ? pop.bar.wingBoxes.center.x + pop.bar.wingBoxes.center.width / 2 : pop.centerAnchored ? pop.bar.width / 2 : pop.host ? pop.host.mid : 0) - pop.panelW / 2
    readonly property bool cutJoin: Boolean(pop.morph && (pop.host.chamfer || 0) > 0 && (pop.host.wing || M.notchJoinFor(pop.bar, pop.restX, pop.restX + pop.panelW)))
    readonly property var wingJoin: pop.cutJoin && pop.host.wing ? M.wingJoinFor(pop.bar, pop.host.wing, pop.dx1, pop.dx1 + pop.panelW) : null
    readonly property real hostX1: pop.host ? (pop.continuousHost || pop.cutJoin ? pop.contPad : pop.host.x1) : 0
    readonly property real hostX2: pop.host ? (pop.continuousHost || pop.cutJoin ? pop.bar.width - pop.contPad : pop.host.x2) : pop.bar.width
    readonly property real growAnchorX: pop.morph ? Math.max(0, Math.min(pop.boxW, (pop.centerAnchored ? pop.bar.width / 2 : pop.host.mid) - pop.x0)) : pop.panelW / 2
    readonly property real growAnchorY: pop.opensUp ? pop.boxH - pop.topPad : pop.topPad
    readonly property real growYScale: !pop.morph ? (Theme.reducedMotion || grow.bloom ? 1 : 0.90 + 0.10 * pop.openT) : M.revealScale(pop.openT, Theme.motionStyle, Theme.reducedMotion)
    readonly property real growXScale: !pop.morph ? (Theme.reducedMotion || grow.bloom ? 1 : 0.96 + 0.04 * pop.openT) : pop.growYScale
    readonly property real revealAlpha: grow.bloom ? grow.bloom.page : pop.morph ? M.revealOpacity(pop.openT, Theme.motionStyle, Theme.reducedMotion) : pop.openT
    readonly property real gap: pop.detached ? 4 : grow.bloom || pop.morph || pop.centerAnchored ? 0 : 6
    readonly property bool roundContinuous: Boolean(pop.morph && (pop.host.chamfer || 0) <= 0 && (pop.continuousHost || pop.centerAnchored))
    readonly property var st: !pop.morph ? ({ s: 0, sh: "square", br: 0, bst: "square", hr: 0 })
        : pop.cutJoin ? ({ s: 0, sh: "square", br: 18, bst: "chamfer", hr: 0 })
        : pop.roundContinuous ? ({ s: 14, sh: "round", br: Math.min(18, Math.max(4, Math.round(pop.host.radius || 8) + 4)), bst: "round", hr: 0 })
        : Geom.style(pop.host.kind === "frameless" ? "pill" : pop.host.kind, pop.host.radius || 8, pop.host.chamfer, pop.host.bezelChamfer)
    readonly property real baseMargin: pop.morph ? pop.st.s + pop.line.bleed : 0
    readonly property real swellSide: pop.morph ? Math.max(0, Math.min(Ui.swellRoom, pop.dx1 - pop.baseMargin, pop.bar.width - pop.dx1 - pop.panelW - pop.baseMargin)) : 0   // free window for the outline to swell with the screen frame
    readonly property real margin: pop.baseMargin + pop.swellSide; readonly property var swell: pop.morph ? Ui.panelSwell(pop.bar, (pop.bar.screenOriginX || 0) + pop.x0, pop.swellSide, Ui.swellRoom, pop.openT) : null
    readonly property real topPad: pop.morph ? pop.st.s + pop.st.hr + 3 : 0
    readonly property real edgeMin: pop.morph && pop.host.kind === "bezel" ? Math.max(ShellState.bezelLeft, ShellState.bezelRight) + (Ui.swellRoom > 0 ? 16 : 8) : pop.morph && (pop.host.kind === "ruler" || pop.hostX1 <= 0) ? 0 : (pop.host ? pop.host.inset : 12)
    readonly property real dx1: {   // centred on the module (or bar center in notch mode), kept on screen
        if (!pop.morph) return 0
        let a = pop.cutJoin && pop.host.wing === "center" ? Math.round(pop.restX) : pop.centerAnchored
            ? Math.round((pop.bar.width - pop.panelW) / 2)
            : Math.max(pop.edgeMin, Math.min(pop.host.mid - pop.panelW / 2, pop.bar.width - pop.edgeMin - pop.panelW))
        if (Math.abs(a - pop.hostX1) < 24) a = pop.hostX1
        else if (Math.abs(a + pop.panelW - pop.hostX2) < 24) a = pop.hostX2 - pop.panelW
        const left = Math.max(pop.baseMargin, pop.edgeMin)
        return Math.round(Math.max(left, Math.min(pop.bar.width - left - pop.panelW, a)))
    }
    readonly property real x0: pop.dx1 - pop.margin; readonly property real strokeHalf: pop.line.on ? pop.line.width / 2 : 0
    readonly property var outline: pop.morph ? pop.outlineAt(grow.x, grow.width, grow.height, grow.s, grow.br) : null
    function outlineAt(x, w, h, s, br) {   // the line runs inside the box (PopoutGrow.half), sharp like the bar's own
        const i = pop.strokeHalf
        return Geom.paths({ hx1: pop.hostX1 + (pop.continuousHost ? 0 : pop.strokeHalf) - pop.x0, hx2: pop.hostX2 - (pop.continuousHost ? 0 : pop.strokeHalf) - pop.x0, dx1: x + i, dx2: x + w - i, T: pop.topPad - i, d: h, s: s > 0 ? s + i : 0, sh: pop.st.sh, hr: pop.st.hr, br: br, bst: pop.st.bst })
    }
    readonly property var fillSpec: Theme.barPopoutFill(pop.bar, pop.host ? pop.hostT : 36, pop.bar.bentoOpener || pop.host)
    // measured: this popup surface composites with alpha ≈ sqrt(a) (0.80 → 0.905, 0.95 → 0.975) while the bar's layer
    // surface blends as written, so the slab read darker than the bar it grows out of. Its own fill is drawn at a² so
    // the two meet at the same tone (BentoSeam, in the bar window, keeps the plain spec).
    readonly property var windowFillSpec: { const s = pop.fillSpec, f = c => Qt.rgba(c.r, c.g, c.b, c.a * c.a); return s ? Object.assign({}, s, { start: f(s.start), end: f(s.end) }) : null }
    readonly property var line: Theme.barPopoutStroke(pop.bar, pop.bar.bentoOpener || pop.host)
    readonly property int drillBayIndex: LayoutMath.findCardBay(ControlCenterService.bays,
        pop.view === "agenda" ? "calendar" : pop.view === "power" ? "telemetry" : pop.view === "media" ? "media" : "controls")
    readonly property alias boxItem: slab
    readonly property point prismOrigin: Qt.point((pop.bar.windowOrigin !== undefined ? pop.bar.windowOrigin.x : (pop.bar.screenOriginX || 0) + (pop.bar.screen ? pop.bar.screen.x : 0)) + pop.boxX,
                                                  (pop.bar.windowOrigin !== undefined ? pop.bar.windowOrigin.y : (pop.bar.screenOriginY || 0) + (pop.bar.screen ? pop.bar.screen.y : 0)) + pop.boxY)
    readonly property point dotPointer: bentoHover.hovered ? Qt.point(bentoHover.point.position.x - pop.room, bentoHover.point.position.y - pop.roomTop) : Qt.point(-1, -1)
    readonly property real mouthX1: pop.morph ? (pop.dx1 - pop.st.s) : pop.boxX
    readonly property real mouthX2: pop.morph ? (pop.dx1 + pop.panelW + pop.st.s) : (pop.boxX + pop.panelW)
    // the module islands' notch rule (M.notchJoinFor): a mouth touching a notch hangs from its floor (NotchMotionHost widens it)
    readonly property var notchJoin: pop.morph ? M.notchJoinFor(pop.bar, pop.mouthX1, pop.mouthX2, pop.cutJoin ? 0 : undefined) : null; readonly property real hostT: pop.notchJoin ? pop.notchJoin.T : pop.host ? pop.host.T : 0

    property string pwTargetSsid: ""
    property date agendaDate: ChronoService.zoned(new Date())
    property string prevView: ""; property string _lastView: ""
    property real slideT: 1
    property int slideDir: 1
    readonly property bool sliding: slideAnim.running
    property real openT: Theme.reducedMotion ? 1 : 0
    property real openV: 0                               // SpringTravel velocity: a reversal carries on from it
    property bool closing: false
    property bool grabReady: false
    function armGrab() { Qt.callLater(() => { if (pop.visible && !pop.closing) pop.grabReady = true }) }
    property bool editLayout: false
    property int textFocusCount: 0
    property var returnFocus: null

    property string dragCardId: ""
    property real dragX: 0
    property real dragY: 0
    property int dropBay: -1
    property int dropIndex: 0

    readonly property real glintValue: panelGlint.value
    readonly property var home: ({
        mediaRow: slab.findCardControl("mediaRow"),
        lumRow: slab.findCardControl("lumRow"),
        glassTile: slab.findCardControl("glassTile")
    })

    signal changed()
    onChanged: panelGlint.trigger()

    readonly property real boxW: pop.morph ? pop.panelW + pop.margin * 2 : pop.panelW
    readonly property real boxH: pop.morph ? pop.topPad + slab.height + pop.line.bleed + Ui.swellRoom : slab.height + pop.gap
    // around it, free window for its shadow; none towards the bar it hangs from. boxX, boxY: the box's place in the bar's window
    readonly property real room: grow.bloom ? 0 : Shadows.room; readonly property real roomTop: grow.bloom ? (pop.opensUp ? pop.maxH - pop.boxH : 0) : pop.opensUp || pop.isRail ? pop.room : 0
    readonly property real boxX: pop.anchor.rect.x + pop.room; readonly property real boxY: pop.anchor.rect.y + pop.roomTop
    implicitWidth: pop.boxW + 2 * pop.room
    implicitHeight: grow.bloom ? pop.maxH : pop.boxH + pop.roomTop + (pop.opensUp ? 0 : pop.room)
    mask: Region { item: unroll }
    color: "transparent"
    visible: !pop.parked && (grow.page.ready || pop.closing)
    grabFocus: pop.keyboardOpened
    onVisibleChanged: {
        if (visible) pop.armGrab()
        else {
            pop.grabReady = false
            if (!pop.parked && pop.bar && pop.bar.bentoView !== "") pop.bar.bentoView = ""
        }
    }

    anchor {
        window: pop.bar
        adjustment: pop.morph || grow.bloom ? PopupAdjustment.None : PopupAdjustment.Slide      // the panel keeps itself on the screen; its room for a shadow may reach past it
        rect.x: grow.bloom ? grow.bloom.pageX(pop.panelW) : -pop.room + (pop.morph ? Math.round(pop.x0) : pop.isRail
            ? (pop.bar.isRight ? Shadows.room - pop.panelW - 6 : pop.bar.width - Shadows.room + 6)
            : pop.centerAnchored ? Math.round((pop.bar.width - pop.panelW) / 2)
            : Math.round(Math.max(12, Math.min(pop.bar.width - pop.panelW - 12, pop.bar.bentoAnchorX - pop.panelW / 2))))
        rect.y: grow.bloom ? grow.bloom.pageY(pop.maxH) : -pop.roomTop + (pop.morph ? Math.round(pop.opensUp ? pop.hostT - pop.boxH + pop.topPad : pop.hostT - pop.topPad)
              : pop.isRail ? Math.round(Math.max(8, ((pop.bar.height || 600) - pop.boxH) / 2))
              : pop.detached && pop.host ? Math.round(pop.host.T - (pop.opensUp ? pop.boxH : 0))
              : pop.opensUp ? (pop.host ? Math.round(pop.host.T) - pop.boxH : (pop.bar.plateY || 0) - pop.boxH + 2)      // the bar window also holds the islands' room above the bar
              : (pop.bar.barSurfaceH !== undefined ? pop.bar.barSurfaceH : pop.bar.implicitHeight) - (pop.centerAnchored ? 1 : 2))
    }

    function registerTextFocus(on) { pop.textFocusCount = Math.max(0, pop.textFocusCount + (on ? 1 : -1)) }
    function openSubView(v, opener) {
        pop.editLayout = false
        if (pop.view === "home") pop.returnFocus = opener || null
        pop.bar.openBento(v)
    }
    function openAgenda(date, opener) {
        pop.agendaDate = date
        pop.openSubView("agenda", opener)
    }
    function findCardControl(propName) { return slab.findCardControl(propName) }
    function pageItem(n) { return n === "home" ? pop.home : slab.pageItem(n) }

    function handleKey(text) {
        if (pop.textFocusCount > 0) return ""
        const lower = String(text || "").toLowerCase()
        if (lower === "e") {
            pop.editLayout = !pop.editLayout
            if (pop.editLayout && pop.view !== "home") pop.bar.openBento("home")
            return "toggle-edit"
        }
        const action = BentoLogic.keyAction(text)
        if (action.indexOf("toggle-") === 0 && pop.view === "home" && !pop.editLayout) {
            slab.findCardControl("quickControlCard")?.activateSlot(Number(lower) - 1)
        } else if (action.indexOf("view-") === 0) pop.openSubView(action.slice(5))
        else if (action === "play-pause") MprisService.togglePlay()
        return action
    }

    function back() {
        if (pop.editLayout) pop.editLayout = false
        else if (pop.view !== "home") pop.bar.openBento("home")
        else { const backItem = pop.keyboardOpened ? pop.bar.bentoOpener : null; pop.requestClose(); if (backItem) Ui.returnKeys(pop.bar, backItem) }
    }

    function requestClose() {
        if (pop.closing) return
        if (Theme.reducedMotion) { pop.bar.bentoView = ""; return }
        pop.closing = true
        travel.go(0)
    }

    // WS4 M1: a press during the 140 ms close reverses it from where it is instead of being swallowed
    function cancelClose() {
        if (!pop.closing) return
        pop.closing = false
        travel.go(1)   // the spring keeps its velocity, so the close turns round without a jolt
        Qt.callLater(pop.focusCurrentView)
    }

    function beginDrag(cardId, pt) { pop.dragCardId = cardId; pop.dragX = pt.x; pop.dragY = pt.y; const t = slab.dropTargetAt(pt); pop.dropBay = t.bay; pop.dropIndex = t.index }
    function updateDrag(pt) { if (!pop.dragCardId) return; pop.dragX = pt.x; pop.dragY = pt.y; const t = slab.dropTargetAt(pt); pop.dropBay = t.bay; pop.dropIndex = t.index }
    function endDrag() { if (pop.dragCardId && pop.dropBay >= 0) { ControlCenterService.moveCard(pop.dragCardId, pop.dropBay, pop.dropIndex); pop.changed() } pop.cancelDrag() }
    function cancelDrag() { pop.dragCardId = ""; pop.dropBay = -1; pop.dropIndex = 0 }

    onViewChanged: {
        if (!pop.view) return
        if (!park.held) { pop._lastView = pop.view; return }   // reopening from parked: a fresh open, no slide
        if (pop.view !== "home") pop.editLayout = false
        pop.prevView = pop._lastView
        pop._lastView = pop.view
        if (!pop.prevView || pop.prevView === pop.view) return
        pop.slideDir = pop.view === "home" ? -1 : 1
        Qt.callLater(pop.focusCurrentView)
        if (Theme.reducedMotion) { slideAnim.stop(); pop.slideT = 1 } else { pop.slideT = 0; slideAnim.restart() }
    }
    function focusCurrentView() {
        if (pop.closing || !pop.view) return
        slab.focusView(pop.view, pop.returnFocus)
        if (pop.view === "home") pop.returnFocus = null
    }
    Component.onCompleted: {
        if (pop.parked) return                          // built ahead of time: BentoPark.wake() opens it
        park.hold(true)
        NetworkService.refreshStatus()
        pop._lastView = pop.view
        travel.go(1)
        if (pop.visible) pop.armGrab()
        Qt.callLater(pop.focusCurrentView)
    }
    Component.onDestruction: {
        seam.visible = false
        seam.parent = null
        park.hold(false)
    }
    function travelStop() { travel.stop(); pop.openT = Theme.reducedMotion ? 1 : 0; pop.openV = 0 }
    function travelOpen() { travel.go(1); Qt.callLater(pop.focusCurrentView) }
    BentoPark { id: park; pop: pop }
    CornerClaim {   // the notification stack opens beside the slab
        name: "bento"; low: pop.opensUp; active: pop.visible; screen: pop.bar ? pop.bar.screen : null
        x1: (pop.bar ? pop.bar.screenOriginX || 0 : 0) + pop.boxX + (pop.morph ? pop.margin : 0); x2: x1 + pop.panelW
    }

    GlintPulse { id: panelGlint; active: pop.visible && pop.bar.prismRimOn }
    // the islands' spring (components/Spring.js): open and close are the same motion as BarPopoutStage's
    SpringTravel { id: travel; target: pop; property: "openT"; velocityProperty: "openV"; onFinished: { if (pop.closing && pop.openT <= 0) pop.bar.bentoView = ""; else if (!pop.closing && pop.openT >= 1) panelGlint.trigger() } }
    NumberAnimation { id: slideAnim; target: pop; property: "slideT"; from: 0; to: 1; duration: Theme.animMs(170); easing.type: Easing.OutCubic; onFinished: panelGlint.trigger() }
    BentoViews { id: viewsObj; panel: pop }

    HoverHandler { id: bentoHover; enabled: Boolean(pop.bar && pop.bar.dotEnabled && pop.bar.dotSettings?.dotPointer !== false) }

    HyprlandFocusGrab {
        // Popup only: including the bar let the compositor keep keyboard focus on the bar, so the popup's
        // TextInputs (Notes, Wi-Fi password) never received keys for a mouse-opened panel.
        windows: [pop]
        active: pop.visible && pop.grabReady && !pop.closing && !pop.keyboardOpened && !ControlCenterService.pickingImage
        onCleared: pop.requestClose()
    }

    // the popup window sits above the bar: from the bar edge down only, so the fused outline never covers a module
    // (BentoSeam repaints the join on the bar's chassis, under the modules)
    // island motion (BentoGrow, as BarPopoutStage): with "slide" the outline grows out of the bar edge and the slab slides in
    // behind it; fade / pop / zoom presets add their opacity and scale exactly as the islands do
    BentoGrow { id: grow; pop: pop; slab: slab }
    Item {
        id: unroll
        visible: !pop.parked
        x: pop.room; y: pop.roomTop
        width: pop.boxW; height: pop.boxH
        Item {
            x: grow.x; y: grow.y; width: grow.width; height: grow.height; opacity: pop.revealAlpha
            ShadowCaster { on: !grow.bloom && grow.height > 8; radius: pop.cutJoin ? 0 : pop.morph ? grow.br : slab.effRadius; chamfer: pop.cutJoin ? grow.br : pop.morph ? 0 : slab.effChamfer }
        }
        Item {
            id: finishClip
            y: pop.morph && !pop.opensUp && pop.bar && (pop.bar.chassis || (pop.host && pop.host.item)) ? pop.topPad + 1 : 0
            width: pop.boxW; height: pop.boxH - y; clip: y > 0
            PopoutOutline {                                     // the fused island + slab outline (morph; shared popout finish)
                visible: pop.morph
                y: -finishClip.y; width: pop.boxW; height: pop.boxH
                opacity: pop.revealAlpha
                line: pop.line; fillSpec: pop.windowFillSpec; swell: pop.swell
                fillPath: pop.outline ? pop.outline.fill : ""
                strokePath: pop.outline ? pop.outline.stroke : ""
                innerX1: pop.morph ? grow.x : NaN; innerX2: grow.x + grow.width
                innerNear: pop.topPad - pop.strokeHalf; innerFar: pop.topPad + grow.height
                innerCorner: pop.st.bst === "square" ? 0 : grow.br; innerChamfer: pop.st.bst !== "round"
                gradTop: pop.topPad - pop.strokeHalf; gradBottom: pop.topPad + grow.height
                transform: [
                    Scale { origin.y: pop.boxH / 2; yScale: pop.opensUp ? -1 : 1 },
                    Scale { origin.x: pop.growAnchorX; origin.y: pop.growAnchorY; xScale: pop.growXScale; yScale: pop.growYScale }
                ]
            }
        }
        PopoutGrowClip {
            box: grow; moving: grow.moving; slide: grow.slide
            BentoDots { pop: pop; pointerInside: bentoHover.hovered; clipTop: finishClip.y }
            BentoSlab {
                id: slab
                panel: pop
                views: viewsObj
                x: pop.morph ? pop.margin : 0
                y: pop.morph ? (pop.opensUp ? pop.boxH - pop.topPad - slab.height : pop.topPad) : pop.opensUp ? 0 : pop.gap
                useBezelFinish: !pop.morph && !grow.bloom && Boolean(pop.bar && pop.bar.bezelMerged)
                fillMode: pop.morph || grow.bloom || pop.detached ? "none" : slab._bezelOn ? ShellState.bezelFinish.fill : slab.inh("fill", "solid")      // morph: the outline above is the chassis
                borderMode: pop.morph || grow.bloom || pop.detached && !pop.line.on ? "none" : slab._bezelOn ? ShellState.bezelFinish.border : slab.inh("border", "hairline")
                textFloor: pop.morph ? 0 : pop.detached ? 0.94 : 0.86
                opacity: pop.revealAlpha
                transform: [
                    Translate { y: pop.morph || grow.bloom ? 0 : (pop.opensUp ? 8 : -8) * (1 - pop.openT) },
                    Scale { origin.x: Math.max(0, pop.growAnchorX - slab.x); origin.y: pop.opensUp ? slab.height : 0; xScale: pop.morph ? pop.growXScale : 1; yScale: pop.morph ? pop.growYScale : 1 }
                ]
            }
        }

        Item {
            id: rimClip; y: finishClip.y
            width: pop.boxW; height: pop.boxH - y; clip: y > 0
            PrismRim {
                readonly property bool rimOn: Boolean(pop.morph && pop.visible && pop.bar && pop.bar.prismRimOn && pop.line.on)
                visible: rimOn; active: rimOn
                y: -rimClip.y; width: pop.boxW; height: pop.boxH
                opacity: pop.revealAlpha
                path: pop.outline ? pop.outline.stroke : ""; swell: pop.swell; swellBox: Qt.rect(grow.x, pop.topPad - pop.strokeHalf, grow.width, grow.height + pop.strokeHalf)
                rimWidth: Math.max(1.25, pop.line.width)
                windowOrigin: pop.prismOrigin; glint: pop.glintValue; phase: pop.openT < 1 || pop.slideT < 1 ? 1 : 0
                transform: [
                    Scale { origin.y: pop.boxH / 2; yScale: pop.opensUp ? -1 : 1 },
                    Scale { origin.x: pop.growAnchorX; origin.y: pop.growAnchorY; xScale: pop.growXScale; yScale: pop.growYScale }
                ]
            }
        }
    }
    PanelShadows { part: "control"; nearTop: pop.opensUp ? 0 : pop.roomTop + (pop.morph ? pop.topPad : 0) }
    BentoMouthGap { host: pop }                        // bars without island metrics (side rails, corner docks)

    BentoSeam { id: seam; pop: pop; slab: slab; grow: grow }
}
