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

// BentoControlCenter — center-notch morphed PopupWindow hosting BentoSlab (3-Bay Cockpit Slab).
PopupWindow {
    id: pop
    required property var bar
    property bool keyboardOpened: false

    readonly property string view: pop.bar.bentoView
    readonly property bool opensUp: pop.bar.isBottom
    readonly property bool cockpit: (ShellState.bar(pop.bar.barId).shape || "") === "notch"
    readonly property var slabSize: LayoutMath.clampSlabWidth(pop.bar.width)
    readonly property bool twoCol: pop.slabSize.twoCol
    readonly property real panelW: pop.slabSize.panelW
    readonly property real maxH: Math.min(520, Math.max(110,
        (pop.bar.screen?.height ?? 1080) - (pop.bar.barSurfaceH !== undefined ? pop.bar.barSurfaceH : pop.bar.height) - pop.topPad - pop.gap - 12))
    readonly property bool inTabs: (pop.bar.frameMode || "") === "tabs"
    readonly property bool centerAnchored: !pop.opensUp && !pop.inTabs && pop.cockpit && Math.abs(pop.bar.bentoAnchorX - pop.bar.width / 2) < 140
    readonly property var host: pop.bar.bentoHost || null
    readonly property bool morph: !pop.opensUp && pop.host !== null
    readonly property bool continuousHost: Boolean(pop.morph && !pop.inTabs && pop.host.kind !== "notch" && pop.host.kind !== "frameless"
        && (pop.bar.shape === "full" || pop.bar.shape === "notch" || pop.bar.shape === "pill" || pop.bar.bezelMerged))
    readonly property real contPad: (pop.bar.bezelMerged || pop.bar.attach === "flush") ? 0 : pop.bar.inset
    readonly property real hostX1: pop.host ? (pop.continuousHost ? pop.contPad : pop.host.x1) : 0
    readonly property real hostX2: pop.host ? (pop.continuousHost ? pop.bar.width - pop.contPad : pop.host.x2) : pop.bar.width
    readonly property real growAnchorX: pop.morph ? Math.max(0, Math.min(pop.implicitWidth, (pop.centerAnchored ? pop.bar.width / 2 : pop.host.mid) - pop.x0)) : pop.panelW / 2
    readonly property real growAnchorY: pop.opensUp ? pop.implicitHeight - pop.topPad : pop.topPad
    readonly property real growYScale: Theme.reducedMotion ? 1 : (0.90 + 0.10 * pop.openT)
    readonly property real growXScale: Theme.reducedMotion ? 1 : (0.96 + 0.04 * pop.openT)
    readonly property real gap: pop.morph || pop.centerAnchored ? 0 : 6
    readonly property bool roundContinuous: Boolean(pop.morph && (pop.host.chamfer || 0) <= 0 && (pop.continuousHost || pop.host.kind === "notch" || pop.centerAnchored))
    readonly property var st: !pop.morph ? ({ s: 0, sh: "square", br: 0, bst: "square", hr: 0 })
        : pop.roundContinuous ? ({ s: 14, sh: "round", br: Math.min(18, Math.max(4, Math.round(pop.host.radius || 8) + 4)), bst: "round", hr: 0 })
        : Geom.style(pop.host.kind === "frameless" ? "pill" : pop.host.kind, pop.host.radius || 8, pop.host.chamfer, pop.host.bezelChamfer)
    readonly property real margin: pop.morph ? pop.st.s + 2 : 0
    readonly property real topPad: pop.morph ? pop.st.s + pop.st.hr + 3 : 0
    readonly property real edgeMin: pop.morph && (pop.host.kind === "ruler" || pop.host.kind === "bezel" || pop.hostX1 <= 0) ? 0 : (pop.host ? pop.host.inset : 12)
    readonly property real dx1: {   // centred on the module (or bar center in notch mode), kept on screen
        if (!pop.morph) return 0
        let a = pop.centerAnchored
            ? Math.round((pop.bar.width - pop.panelW) / 2)
            : Math.max(pop.edgeMin, Math.min(pop.host.mid - pop.panelW / 2, pop.bar.width - pop.edgeMin - pop.panelW))
        if (Math.abs(a - pop.hostX1) < 24) a = pop.hostX1
        else if (Math.abs(a + pop.panelW - pop.hostX2) < 24) a = pop.hostX2 - pop.panelW
        const left = Math.max(pop.margin, pop.edgeMin)
        return Math.round(Math.max(left, Math.min(pop.bar.width - pop.margin - pop.panelW, a)))
    }
    readonly property real x0: pop.dx1 - pop.margin
    readonly property var outline: pop.morph
        ? Geom.paths({ hx1: pop.hostX1 - pop.x0, hx2: pop.hostX2 - pop.x0, dx1: pop.margin, dx2: pop.margin + pop.panelW, T: pop.topPad,
                       d: slab.height, s: pop.st.s, sh: pop.st.sh, hr: pop.st.hr, br: pop.st.br, bst: pop.st.bst }) : null
    readonly property var fillSpec: Theme.barPopoutFill(pop.bar, pop.host ? pop.host.T : 36, pop.host)
    readonly property var line: Theme.barPopoutStroke(pop.bar, pop.host)
    readonly property int drillBayIndex: LayoutMath.findCardBay(ControlCenterService.bays,
        pop.view === "agenda" ? "calendar" : pop.view === "power" ? "telemetry" : pop.view === "media" ? "media" : "controls")
    readonly property alias boxItem: slab
    readonly property point prismOrigin: Qt.point(pop.bar.windowOrigin.x + pop.anchor.rect.x, pop.bar.windowOrigin.y + pop.anchor.rect.y)
    readonly property point dotPointer: bentoHover.hovered ? bentoHover.point.position : Qt.point(-1, -1)
    readonly property real mouthX1: pop.morph ? (pop.dx1 - pop.st.s) : pop.anchor.rect.x
    readonly property real mouthX2: pop.morph ? (pop.dx1 + pop.panelW + pop.st.s) : (pop.anchor.rect.x + pop.panelW)

    property string pwTargetSsid: ""
    property date agendaDate: ChronoService.zoned(new Date())
    property string prevView: ""
    property string _lastView: ""
    property real slideT: 1
    property int slideDir: 1
    readonly property bool sliding: slideAnim.running
    property real openT: Theme.reducedMotion ? 1 : 0
    property bool closing: false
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
    implicitHeight: pop.morph ? pop.topPad + slab.height + 2 : slab.height + pop.gap
    color: "transparent"
    visible: true
    grabFocus: pop.keyboardOpened
    onVisibleChanged: if (!visible && pop.keyboardOpened) pop.bar.bentoView = ""

    anchor {
        window: pop.bar
        rect.x: pop.morph ? Math.round(pop.x0) : pop.centerAnchored
            ? Math.round((pop.bar.width - pop.panelW) / 2)
            : Math.round(Math.max(12, Math.min(pop.bar.width - pop.panelW - 12, pop.bar.bentoAnchorX - pop.panelW / 2)))
        rect.y: pop.morph ? Math.round(pop.opensUp ? pop.host.T - pop.implicitHeight + pop.topPad : pop.host.T - pop.topPad)
              : pop.opensUp ? -pop.implicitHeight + 2 : (pop.bar.barSurfaceH !== undefined ? pop.bar.barSurfaceH : pop.bar.implicitHeight) - (pop.centerAnchored ? 1 : 2)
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
        else pop.requestClose()
    }

    function requestClose() {
        if (pop.closing) return
        if (Theme.reducedMotion) { pop.bar.bentoView = ""; return }
        pop.closing = true
        openAnim.stop()
        closeAnim.restart()
    }

    // WS4 M1: a press during the 140 ms close reverses it from where it is instead of being swallowed
    function cancelClose() {
        if (!pop.closing) return
        closeAnim.stop()
        pop.closing = false
        openAnim.from = pop.openT
        openAnim.restart()
        Qt.callLater(pop.focusCurrentView)
    }

    function beginDrag(cardId, pt) {
        pop.dragCardId = cardId
        pop.dragX = pt.x; pop.dragY = pt.y
        const t = slab.dropTargetAt(pt)
        pop.dropBay = t.bay; pop.dropIndex = t.index
    }

    function updateDrag(pt) {
        if (!pop.dragCardId) return
        pop.dragX = pt.x; pop.dragY = pt.y
        const t = slab.dropTargetAt(pt)
        pop.dropBay = t.bay; pop.dropIndex = t.index
    }

    function endDrag() {
        if (pop.dragCardId && pop.dropBay >= 0) {
            ControlCenterService.moveCard(pop.dragCardId, pop.dropBay, pop.dropIndex)
            pop.changed()
        }
        pop.cancelDrag()
    }

    function cancelDrag() {
        pop.dragCardId = ""
        pop.dropBay = -1
        pop.dropIndex = 0
    }

    onViewChanged: {
        if (!pop.view) return
        if (pop.view !== "home") pop.editLayout = false
        pop.prevView = pop._lastView
        pop._lastView = pop.view
        if (!pop.prevView || pop.prevView === pop.view) return
        pop.slideDir = pop.view === "home" ? -1 : 1
        Qt.callLater(pop.focusCurrentView)
        if (Theme.reducedMotion) { slideAnim.stop(); pop.slideT = 1 } else slideAnim.restart()
    }
    function focusCurrentView() {
        if (pop.closing || !pop.view) return
        slab.focusView(pop.view, pop.returnFocus)
        if (pop.view === "home") pop.returnFocus = null
    }
    Component.onCompleted: {
        SystemStats.users++; BrightnessService.users++; MprisService.users++
        NetworkService.refreshStatus()
        pop._lastView = pop.view
        if (!Theme.reducedMotion) openAnim.restart()
        else pop.openT = 1
        Qt.callLater(pop.focusCurrentView)
    }
    Component.onDestruction: {
        seam.visible = false
        seam.parent = null
        SystemStats.users = Math.max(0, SystemStats.users - 1)
        BrightnessService.users = Math.max(0, BrightnessService.users - 1)
        MprisService.users = Math.max(0, MprisService.users - 1)
    }

    GlintPulse { id: panelGlint; active: pop.visible && pop.bar.prismRimOn }
    NumberAnimation { id: openAnim; target: pop; property: "openT"; from: 0; to: 1; duration: Theme.animMs(190); easing.type: Easing.OutCubic }
    NumberAnimation { id: closeAnim; target: pop; property: "openT"; from: pop.openT; to: 0; duration: Theme.animMs(140); easing.type: Easing.InCubic; onFinished: pop.bar.bentoView = "" }
    NumberAnimation { id: slideAnim; target: pop; property: "slideT"; from: 0; to: 1; duration: Theme.animMs(170); easing.type: Easing.OutCubic }
    BentoViews { id: viewsObj; panel: pop }

    HoverHandler {
        id: bentoHover
        enabled: Boolean(pop.bar && pop.bar.dotEnabled && pop.bar.dotSettings?.dotPointer !== false)
    }

    HyprlandFocusGrab {
        windows: [pop, pop.bar]
        active: pop.visible && !pop.keyboardOpened && !ControlCenterService.pickingImage
        onCleared: pop.requestClose()
    }

    Shape {                                             // the fused island + slab outline (morph)
        visible: pop.morph
        width: pop.implicitWidth; height: pop.implicitHeight
        preferredRendererType: Shape.CurveRenderer; opacity: pop.openT
        transform: [
            Scale { origin.y: pop.implicitHeight / 2; yScale: pop.opensUp ? -1 : 1 },
            Scale { origin.x: pop.growAnchorX; origin.y: pop.growAnchorY; xScale: pop.growXScale; yScale: pop.growYScale }
        ]
        LinearGradient { id: bentoGrad; x1: 0; y1: pop.topPad; x2: 0; y2: pop.topPad + slab.height; GradientStop { position: 0; color: pop.fillSpec.start } GradientStop { position: 1; color: pop.fillSpec.end } }
        ShapePath { fillColor: pop.fillSpec.gradient ? "transparent" : pop.fillSpec.start; fillGradient: pop.fillSpec.gradient ? bentoGrad : null; strokeColor: "transparent"; PathSvg { path: pop.outline ? pop.outline.fill : "" } }
        ShapePath { fillColor: "transparent"; strokeColor: pop.line.halo; strokeWidth: pop.line.on ? pop.line.width + 3 : -1; PathSvg { path: pop.outline ? pop.outline.stroke : "" } }   // glow halo, under the line
        ShapePath {
            fillColor: "transparent"
            strokeColor: pop.line.color
            strokeWidth: pop.line.on ? pop.line.width : -1
            strokeStyle: pop.line.dashed ? ShapePath.DashLine : ShapePath.SolidLine
            PathSvg { path: pop.outline ? pop.outline.stroke : "" }
        }
    }
    DotVisualizer {
        readonly property var dotCfg: pop.bar && pop.bar.dotSettings ? pop.bar.dotSettings : ({})
        readonly property bool activeDots: Boolean(pop.morph && pop.bar && pop.bar.dotEnabled && dotCfg.dotFlip !== true)
        visible: activeDots
        width: pop.implicitWidth; height: pop.implicitHeight
        opacity: pop.openT
        outline: activeDots && pop.outline ? pop.outline.fill : ""
        fromTop: pop.opensUp
        pointerX: pop.dotPointer.x; pointerY: pop.dotPointer.y
        pointerInside: bentoHover.hovered
        intensity: dotCfg.dotIntensity ?? 0.65
        levels: AudioService.spectrum
        edgeInset: Math.max(2, 1 + Number(ShellState.barValue(pop.bar.barId, "borderSize") ?? 1))
        maxLift: Math.min(18, Math.max(5, (pop.bar.barH || 30) * 0.6))
        sideFade: 0; sandbox: true
        cascadeStartY: pop.topPad
        cascadeH: pop.morph && !pop.opensUp ? Math.min(110, Math.max(56, slab.height * 0.24)) : 0
        transform: [
            Scale { origin.y: pop.implicitHeight / 2; yScale: pop.opensUp ? -1 : 1 },
            Scale { origin.x: pop.growAnchorX; origin.y: pop.growAnchorY; xScale: pop.growXScale; yScale: pop.growYScale }
        ]
    }
    Rectangle {                                         // bars without island metrics (side rails, corner docks)
        visible: pop.gap > 0 && !pop.morph
        x: Math.round(Math.max(16, Math.min(pop.width - 16, pop.bar.bentoAnchorX - pop.anchor.rect.x)))
        y: pop.opensUp ? slab.height : 0
        width: 1; height: pop.gap
        color: Theme.decor
    }

    BentoSlab {
        id: slab
        panel: pop
        views: viewsObj
        x: pop.morph ? pop.margin : 0
        y: pop.morph ? (pop.opensUp ? pop.implicitHeight - pop.topPad - slab.height : pop.topPad) : pop.opensUp ? 0 : pop.gap
        fillMode: pop.morph ? "none" : slab.inh("fill", "solid")      // morph: the outline above is the chassis
        borderMode: pop.morph ? "none" : slab.inh("border", "hairline")
        textFloor: pop.morph ? 0 : 0.86
        opacity: pop.openT
        transform: [
            Translate { y: pop.morph ? 0 : (pop.opensUp ? 8 : -8) * (1 - pop.openT) },
            Scale { origin.x: Math.max(0, pop.growAnchorX - slab.x); origin.y: pop.opensUp ? slab.height : 0; xScale: pop.morph ? pop.growXScale : 1; yScale: pop.morph ? pop.growYScale : 1 }
        ]
    }

    PrismRim {
        readonly property bool rimOn: Boolean(pop.morph && pop.visible && pop.bar && pop.bar.prismRimOn && pop.line.on)
        visible: rimOn
        active: rimOn
        width: pop.implicitWidth; height: pop.implicitHeight
        opacity: pop.openT
        path: pop.outline ? pop.outline.stroke : ""
        rimWidth: Math.max(1.25, pop.line.width)
        windowOrigin: pop.prismOrigin
        transform: [
            Scale { origin.y: pop.implicitHeight / 2; yScale: pop.opensUp ? -1 : 1 },
            Scale { origin.x: pop.growAnchorX; origin.y: pop.growAnchorY; xScale: pop.growXScale; yScale: pop.growYScale }
        ]
    }
    Item {
        id: seam
        parent: pop.morph && pop.visible && pop.openT > 0.02 && pop.bar && pop.bar.contentItem ? pop.bar.contentItem : null
        z: 1000
        visible: pop.morph && pop.visible && pop.openT > 0.02 && slab.height > 0
        readonly property real bw: pop.line.on ? Math.max(1, pop.line.width) : 0
        readonly property real dip: Math.min(9, Math.max(0, Number(pop.bar ? pop.bar.notchDepth : 0) || 0))
        x: Math.round(pop.x0); y: Math.round(pop.host ? pop.host.T : 0) - bw - 1
        width: pop.implicitWidth; height: bw + 1 + dip; clip: true; opacity: pop.openT
        Item {
            y: pop.anchor.rect.y - seam.y; width: pop.implicitWidth; height: pop.implicitHeight
            transform: Scale { origin.x: pop.growAnchorX; origin.y: pop.growAnchorY; xScale: pop.growXScale; yScale: pop.growYScale }
            Shape {
                anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                LinearGradient { id: seamGrad; x1: 0; y1: pop.topPad; x2: 0; y2: pop.topPad + slab.height; GradientStop { position: 0; color: pop.fillSpec.start } GradientStop { position: 1; color: pop.fillSpec.end } }
                ShapePath { fillColor: pop.fillSpec.gradient ? "transparent" : pop.fillSpec.start; fillGradient: pop.fillSpec.gradient ? seamGrad : null; strokeWidth: -1; PathSvg { path: pop.outline ? pop.outline.fill : "" } }
                ShapePath { fillColor: "transparent"; strokeColor: pop.line.color; strokeWidth: seam.bw > 0 ? pop.line.width : -1; strokeStyle: pop.line.dashed ? ShapePath.DashLine : ShapePath.SolidLine; PathSvg { path: pop.outline ? pop.outline.stroke : "" } }
            }
            PrismRim {
                visible: Boolean(pop.bar && pop.bar.prismRimOn && seam.bw > 0); active: visible
                width: pop.implicitWidth; height: pop.implicitHeight; path: pop.outline ? pop.outline.stroke : ""; rimWidth: Math.max(1.25, seam.bw); windowOrigin: pop.prismOrigin
            }
        }
    }
}
