pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.bento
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
        (pop.bar.screen?.height ?? 1080) - (isRail ? 24 : ((pop.bar.barSurfaceH !== undefined ? pop.bar.barSurfaceH : pop.bar.height) + pop.topPad + pop.gap + 12))))
    readonly property bool inTabs: (pop.bar.frameMode || "") === "tabs"
    readonly property bool centerAnchored: !pop.opensUp && !isRail && !isCorner && !pop.inTabs && pop.cockpit && Math.abs(pop.bar.bentoAnchorX - pop.bar.width / 2) < 140
    readonly property var host: pop.bar.bentoHost || null
    readonly property bool detached: Boolean(!isRail && !isCorner && pop.bar.popouts?.detached)
    readonly property bool morph: !pop.detached && !pop.opensUp && !isRail && !isCorner && pop.host !== null
    readonly property bool continuousHost: Boolean(pop.morph && !pop.inTabs && pop.host.kind !== "notch" && pop.host.kind !== "frameless"
        && (pop.bar.shape === "full" || pop.bar.shape === "notch" || pop.bar.shape === "pill" || pop.bar.shape === "cutout" || pop.bar.bezelMerged))
    readonly property real contPad: (pop.bar.bezelMerged || pop.bar.attach === "flush") ? 0 : pop.bar.inset
    readonly property real hostX1: pop.host ? (pop.continuousHost ? pop.contPad : pop.host.x1) : 0
    readonly property real hostX2: pop.host ? (pop.continuousHost ? pop.bar.width - pop.contPad : pop.host.x2) : pop.bar.width
    readonly property real growAnchorX: pop.morph ? Math.max(0, Math.min(pop.implicitWidth, (pop.centerAnchored ? pop.bar.width / 2 : pop.host.mid) - pop.x0)) : pop.panelW / 2
    readonly property real growAnchorY: pop.opensUp ? pop.implicitHeight - pop.topPad : pop.topPad
    readonly property real growYScale: !pop.morph ? (Theme.reducedMotion ? 1 : 0.90 + 0.10 * pop.openT) : M.revealScale(pop.openT, Theme.motionStyle, Theme.reducedMotion)
    readonly property real growXScale: !pop.morph ? (Theme.reducedMotion ? 1 : 0.96 + 0.04 * pop.openT) : pop.growYScale
    readonly property real revealAlpha: pop.morph ? M.revealOpacity(pop.openT, Theme.motionStyle, Theme.reducedMotion) : pop.openT
    readonly property real gap: pop.detached ? 4 : pop.morph || pop.centerAnchored ? 0 : 6
    readonly property bool roundContinuous: Boolean(pop.morph && (pop.host.chamfer || 0) <= 0 && (pop.continuousHost || pop.centerAnchored))
    readonly property var st: !pop.morph ? ({ s: 0, sh: "square", br: 0, bst: "square", hr: 0 })
        : pop.roundContinuous ? ({ s: 14, sh: "round", br: Math.min(18, Math.max(4, Math.round(pop.host.radius || 8) + 4)), bst: "round", hr: 0 })
        : Geom.style(pop.host.kind === "frameless" ? "pill" : pop.host.kind, pop.host.radius || 8, pop.host.chamfer, pop.host.bezelChamfer)
    readonly property real baseMargin: pop.morph ? pop.st.s + pop.line.bleed : 0
    readonly property real swellSide: pop.morph ? Math.max(0, Math.min(Ui.swellRoom, pop.dx1 - pop.baseMargin, pop.bar.width - pop.dx1 - pop.panelW - pop.baseMargin)) : 0   // free window for the outline to swell with the screen frame
    readonly property real margin: pop.baseMargin + pop.swellSide; readonly property var swell: pop.morph ? Ui.panelSwell(pop.bar, (pop.bar.screenOriginX || 0) + pop.x0, pop.swellSide, Ui.swellRoom, pop.openT) : null
    readonly property real topPad: pop.morph ? pop.st.s + pop.st.hr + 3 : 0
    readonly property real edgeMin: pop.morph && (pop.host.kind === "ruler" || pop.host.kind === "bezel" || pop.hostX1 <= 0) ? 0 : (pop.host ? pop.host.inset : 12)
    readonly property real dx1: {   // centred on the module (or bar center in notch mode), kept on screen
        if (!pop.morph) return 0
        let a = pop.centerAnchored
            ? Math.round((pop.bar.width - pop.panelW) / 2)
            : Math.max(pop.edgeMin, Math.min(pop.host.mid - pop.panelW / 2, pop.bar.width - pop.edgeMin - pop.panelW))
        if (Math.abs(a - pop.hostX1) < 24) a = pop.hostX1
        else if (Math.abs(a + pop.panelW - pop.hostX2) < 24) a = pop.hostX2 - pop.panelW
        const left = Math.max(pop.baseMargin, pop.edgeMin)
        return Math.round(Math.max(left, Math.min(pop.bar.width - pop.baseMargin - pop.panelW, a)))
    }
    readonly property real x0: pop.dx1 - pop.margin; readonly property real strokeHalf: pop.line.on ? pop.line.width / 2 : 0
    readonly property var outline: pop.morph ? Geom.paths({ hx1: pop.hostX1 + (pop.continuousHost ? 0 : pop.strokeHalf) - pop.x0, hx2: pop.hostX2 - (pop.continuousHost ? 0 : pop.strokeHalf) - pop.x0, dx1: pop.margin, dx2: pop.margin + pop.panelW, T: pop.topPad - pop.strokeHalf, d: slab.height + pop.strokeHalf, s: pop.st.s, sh: pop.st.sh, hr: pop.st.hr, br: pop.st.br, bst: pop.st.bst }) : null
    readonly property var fillSpec: Theme.barPopoutFill(pop.bar, pop.host ? pop.hostT : 36, pop.bar.bentoOpener || pop.host)
    // measured: this popup surface composites with alpha ≈ sqrt(a) (0.80 → 0.905, 0.95 → 0.975) while the bar's layer
    // surface blends as written, so the slab read darker than the bar it grows out of. Its own fill is drawn at a² so
    // the two meet at the same tone (BentoSeam, in the bar window, keeps the plain spec).
    readonly property var windowFillSpec: { const s = pop.fillSpec, f = c => Qt.rgba(c.r, c.g, c.b, c.a * c.a); return s ? Object.assign({}, s, { start: f(s.start), end: f(s.end) }) : null }
    readonly property var line: Theme.barPopoutStroke(pop.bar, pop.bar.bentoOpener || pop.host)
    readonly property int drillBayIndex: LayoutMath.findCardBay(ControlCenterService.bays,
        pop.view === "agenda" ? "calendar" : pop.view === "power" ? "telemetry" : pop.view === "media" ? "media" : "controls")
    readonly property alias boxItem: slab
    readonly property point prismOrigin: Qt.point((pop.bar.windowOrigin !== undefined ? pop.bar.windowOrigin.x : (pop.bar.screenOriginX || 0) + (pop.bar.screen ? pop.bar.screen.x : 0)) + pop.anchor.rect.x,
                                                  (pop.bar.windowOrigin !== undefined ? pop.bar.windowOrigin.y : (pop.bar.screenOriginY || 0) + (pop.bar.screen ? pop.bar.screen.y : 0)) + pop.anchor.rect.y)
    readonly property point dotPointer: bentoHover.hovered ? bentoHover.point.position : Qt.point(-1, -1)
    readonly property real mouthX1: pop.morph ? (pop.dx1 - pop.st.s) : pop.anchor.rect.x
    readonly property real mouthX2: pop.morph ? (pop.dx1 + pop.panelW + pop.st.s) : (pop.anchor.rect.x + pop.panelW)
    // the module islands' notch rule (M.notchJoinFor): a mouth touching a notch hangs from its floor (NotchMotionHost widens it)
    readonly property var notchJoin: pop.morph ? M.notchJoinFor(pop.bar, pop.mouthX1, pop.mouthX2) : null; readonly property real hostT: pop.notchJoin ? pop.notchJoin.T : pop.host ? pop.host.T : 0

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

    implicitWidth: pop.morph ? pop.panelW + pop.margin * 2 : pop.panelW
    implicitHeight: pop.morph ? pop.topPad + slab.height + pop.line.bleed + Ui.swellRoom : slab.height + pop.gap
    color: "transparent"
    visible: !pop.parked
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
        rect.x: pop.morph ? Math.round(pop.x0) : pop.isRail
            ? (pop.bar.isRight ? -pop.panelW - 6 : pop.bar.width + 6)
            : pop.isCorner ? (pop.bar.isRight ? pop.bar.width - pop.panelW : 0)
            : pop.centerAnchored ? Math.round((pop.bar.width - pop.panelW) / 2)
            : Math.round(Math.max(12, Math.min(pop.bar.width - pop.panelW - 12, pop.bar.bentoAnchorX - pop.panelW / 2)))
        rect.y: pop.morph ? Math.round(pop.opensUp ? pop.hostT - pop.implicitHeight + pop.topPad : pop.hostT - pop.topPad)
              : pop.isRail ? Math.round(Math.max(8, ((pop.bar.height || 600) - pop.implicitHeight) / 2))
              : pop.detached && pop.host ? Math.round(pop.host.T - (pop.opensUp ? pop.implicitHeight : 0))
              : pop.opensUp ? -pop.implicitHeight + 2
              : pop.isCorner ? pop.bar.height - 2
              : (pop.bar.barSurfaceH !== undefined ? pop.bar.barSurfaceH : pop.bar.implicitHeight) - (pop.centerAnchored ? 1 : 2)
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

    GlintPulse { id: panelGlint; active: pop.visible && pop.bar.prismRimOn }
    // the islands' spring (components/Spring.js): open and close are the same motion as BarPopoutStage's
    SpringTravel { id: travel; target: pop; property: "openT"; velocityProperty: "openV"; onFinished: { if (pop.closing && pop.openT <= 0) pop.bar.bentoView = ""; else if (!pop.closing && pop.openT >= 1) panelGlint.trigger() } }
    NumberAnimation { id: slideAnim; target: pop; property: "slideT"; from: 0; to: 1; duration: Theme.animMs(170); easing.type: Easing.OutCubic; onFinished: panelGlint.trigger() }
    BentoViews { id: viewsObj; panel: pop }

    HoverHandler {
        id: bentoHover
        enabled: Boolean(pop.bar && pop.bar.dotEnabled && pop.bar.dotSettings?.dotPointer !== false)
    }

    HyprlandFocusGrab {
        // Popup only: including the bar let the compositor keep keyboard focus on the bar, so the popup's
        // TextInputs (Notes, Wi-Fi password) never received keys for a mouse-opened panel.
        windows: [pop]
        active: pop.visible && pop.grabReady && !pop.closing && !pop.keyboardOpened && !ControlCenterService.pickingImage
        onCleared: pop.requestClose()
    }

    // the popup window sits above the bar: from the bar edge down only, so the fused outline never covers a module
    // (BentoSeam repaints the join on the bar's chassis, under the modules)
    // island motion (BarPopoutStage): with "slide" the slab is pushed out from behind the bar edge, corners whole, and
    // pulled back in on close; fade / pop / zoom presets add their opacity and scale exactly as the islands do
    Item {
        id: unroll
        visible: !pop.parked
        readonly property bool sliding: pop.morph && Theme.motionStyle === "slide" && pop.openT < 1
        y: sliding ? pop.topPad : 0
        width: pop.implicitWidth; height: pop.implicitHeight - y
        clip: sliding
        Item {
            y: -unroll.y - (unroll.sliding ? (1 - pop.openT) * (slab.height + pop.line.bleed + pop.st.s + 2) : 0)
            width: pop.implicitWidth; height: pop.implicitHeight
            Item {
                id: finishClip
                y: pop.morph && !pop.opensUp && pop.bar && (pop.bar.chassis || (pop.host && pop.host.item)) ? pop.topPad + 1 : 0
                width: pop.implicitWidth; height: pop.implicitHeight - y; clip: y > 0
                PopoutOutline {                                     // the fused island + slab outline (morph; shared popout finish)
                    visible: pop.morph
                    y: -finishClip.y; width: pop.implicitWidth; height: pop.implicitHeight
                    opacity: pop.revealAlpha
                    line: pop.line; fillSpec: pop.windowFillSpec; swell: pop.swell
                    fillPath: pop.outline ? pop.outline.fill : ""
                    strokePath: pop.outline ? pop.outline.stroke : ""
                    innerX1: pop.morph ? pop.margin : NaN; innerX2: pop.margin + pop.panelW
                    innerNear: pop.topPad - pop.strokeHalf; innerFar: pop.topPad + slab.height
                    innerCorner: pop.st.bst === "square" ? 0 : pop.st.br; innerChamfer: pop.st.bst !== "round"
                    gradTop: pop.topPad - pop.strokeHalf; gradBottom: pop.topPad + slab.height
                    transform: [
                        Scale { origin.y: pop.implicitHeight / 2; yScale: pop.opensUp ? -1 : 1 },
                        Scale { origin.x: pop.growAnchorX; origin.y: pop.growAnchorY; xScale: pop.growXScale; yScale: pop.growYScale }
                    ]
                }
                DotVisualizer {
                    readonly property var dotCfg: pop.bar && pop.bar.dotSettings ? pop.bar.dotSettings : ({})
                    readonly property bool activeDots: Boolean(pop.morph && pop.bar && pop.bar.dotEnabled && dotCfg.dotFlip !== true)
                    visible: activeDots
                    y: -finishClip.y; width: pop.implicitWidth; height: pop.implicitHeight
                    opacity: pop.revealAlpha
                    outline: activeDots && pop.outline ? pop.outline.fill : ""
                    fromTop: pop.opensUp
                    pointerX: pop.dotPointer.x; pointerY: pop.dotPointer.y
                    pointerInside: bentoHover.hovered
                    intensity: dotCfg.dotIntensity ?? 0.65
                    levels: AudioService.spectrum
                    edgeInset: Math.max(2, 1 + (pop.line.on ? pop.line.width : 0))   // the drawn line (frame finish when fused)
                    maxLift: Math.min(18, Math.max(5, (pop.bar.barH || 30) * 0.6))
                    sideFade: 0; sandbox: true
                    cascadeStartY: pop.topPad
                    cascadeH: pop.morph && !pop.opensUp ? Math.min(110, Math.max(56, slab.height * 0.24)) : 0
                    transform: [
                        Scale { origin.y: pop.implicitHeight / 2; yScale: pop.opensUp ? -1 : 1 },
                        Scale { origin.x: pop.growAnchorX; origin.y: pop.growAnchorY; xScale: pop.growXScale; yScale: pop.growYScale }
                    ]
                }
            }
            BentoSlab {
                id: slab
                panel: pop
                views: viewsObj
                x: pop.morph ? pop.margin : 0
                y: pop.morph ? (pop.opensUp ? pop.implicitHeight - pop.topPad - slab.height : pop.topPad) : pop.opensUp ? 0 : pop.gap
                useBezelFinish: !pop.morph && Boolean(pop.bar && pop.bar.bezelMerged)
                fillMode: pop.morph || pop.detached ? "none" : slab._bezelOn ? ShellState.bezelFinish.fill : slab.inh("fill", "solid")      // morph: the outline above is the chassis
                borderMode: pop.morph || pop.detached ? "none" : slab._bezelOn ? ShellState.bezelFinish.border : slab.inh("border", "hairline")
                textFloor: pop.morph ? 0 : pop.detached ? 0.94 : 0.86
                opacity: pop.revealAlpha
                transform: [
                    Translate { y: pop.morph ? 0 : (pop.opensUp ? 8 : -8) * (1 - pop.openT) },
                    Scale { origin.x: Math.max(0, pop.growAnchorX - slab.x); origin.y: pop.opensUp ? slab.height : 0; xScale: pop.morph ? pop.growXScale : 1; yScale: pop.morph ? pop.growYScale : 1 }
                ]
            }

            Item {
                id: rimClip
                y: finishClip.y
                width: pop.implicitWidth; height: pop.implicitHeight - y; clip: y > 0
                PrismRim {
                    readonly property bool rimOn: Boolean(pop.morph && pop.visible && pop.bar && pop.bar.prismRimOn && pop.line.on)
                    visible: rimOn
                    active: rimOn
                    y: -rimClip.y; width: pop.implicitWidth; height: pop.implicitHeight
                    opacity: pop.revealAlpha
                    path: pop.outline ? pop.outline.stroke : ""; swell: pop.swell; swellBox: Qt.rect(pop.margin, pop.topPad - pop.strokeHalf, pop.panelW, slab.height + pop.strokeHalf)
                    rimWidth: Math.max(1.25, pop.line.width)
                    windowOrigin: pop.prismOrigin; glint: pop.glintValue; phase: pop.openT < 1 || pop.slideT < 1 ? 1 : 0
                    transform: [
                        Scale { origin.y: pop.implicitHeight / 2; yScale: pop.opensUp ? -1 : 1 },
                        Scale { origin.x: pop.growAnchorX; origin.y: pop.growAnchorY; xScale: pop.growXScale; yScale: pop.growYScale }
                    ]
                }
            }
        }
    }
    BentoMouthGap { host: pop }                        // bars without island metrics (side rails, corner docks)

    BentoSeam { id: seam; pop: pop; slab: slab }
}
