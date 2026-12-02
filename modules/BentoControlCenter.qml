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
    // the centre-notch slab is the cockpit (notch bar) special case; tabs and every other bar morph out of the opener
    readonly property bool centerAnchored: !pop.opensUp && !pop.inTabs && pop.cockpit && Math.abs(pop.bar.bentoAnchorX - pop.bar.width / 2) < 140
    // island morph: away from the centre notch the slab and its opener island are ONE outline (the Herdr drawer's
    // HerdrGeom.paths: square where they meet, shoulders flaring into the island), not a panel on a connector
    readonly property var host: pop.bar.bentoHost || null
    readonly property bool morph: !pop.centerAnchored && pop.host !== null
    readonly property real growAnchorX: pop.morph ? Math.max(0, Math.min(pop.implicitWidth, pop.host.mid - pop.x0)) : pop.panelW / 2
    readonly property real growAnchorY: pop.opensUp ? pop.implicitHeight - pop.topPad : pop.topPad
    readonly property real growYScale: Theme.reducedMotion ? 1 : (0.90 + 0.10 * pop.openT)
    readonly property real growXScale: Theme.reducedMotion ? 1 : (0.96 + 0.04 * pop.openT)
    readonly property real gap: pop.centerAnchored ? 0 : pop.morph ? 0 : 6
    readonly property var st: pop.morph ? Geom.style(pop.host.kind === "frameless" ? "pill" : pop.host.kind, pop.host.radius || 8, pop.host.chamfer, pop.host.bezelChamfer) : ({ s: 0, sh: "square", br: 0, bst: "square", hr: 0 })
    readonly property real margin: pop.morph ? pop.st.s + 2 : 0
    readonly property real topPad: pop.morph ? pop.st.s + pop.st.hr + 3 : 0
    readonly property real edgeMin: pop.morph && (pop.host.kind === "ruler" || pop.host.kind === "bezel" || pop.host.x1 <= 0) ? 0 : (pop.host ? pop.host.inset : 12)
    readonly property real dx1: {   // centred on the module, kept on screen, snapped flush to a near island edge
        if (!pop.morph) return 0
        let a = Math.max(pop.edgeMin, Math.min(pop.host.mid - pop.panelW / 2, pop.bar.width - pop.edgeMin - pop.panelW))
        if (Math.abs(a - pop.host.x1) < 24) a = pop.host.x1
        else if (Math.abs(a + pop.panelW - pop.host.x2) < 24) a = pop.host.x2 - pop.panelW
        const left = Math.max(pop.margin, pop.edgeMin)
        return Math.round(Math.max(left, Math.min(pop.bar.width - pop.margin - pop.panelW, a)))
    }
    readonly property real x0: pop.dx1 - pop.margin
    readonly property var outline: pop.morph
        ? Geom.paths({ hx1: pop.host.x1 - pop.x0, hx2: pop.host.x2 - pop.x0, dx1: pop.margin, dx2: pop.margin + pop.panelW, T: pop.topPad,
                       d: slab.height, s: pop.st.s, sh: pop.st.sh, hr: pop.st.hr, br: pop.st.br, bst: pop.st.bst }) : null
    readonly property string barFill: ShellState.barValue(pop.bar.barId, "fill") || "solid"
    readonly property color outlineFill: pop.barFill === "glass"
        ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.86, Number(ShellState.barValue(pop.bar.barId, "opacity") ?? 0.92)))
        : Theme.fill(pop.barFill === "none" ? "solid" : pop.barFill, Number(ShellState.barValue(pop.bar.barId, "opacity") ?? 0.92))
    readonly property int drillBayIndex: LayoutMath.findCardBay(ControlCenterService.bays,
        pop.view === "agenda" ? "calendar" : pop.view === "power" ? "telemetry" : pop.view === "media" ? "media" : "controls")
    readonly property alias boxItem: slab
    readonly property point prismOrigin: Qt.point(pop.bar.windowOrigin.x + pop.anchor.rect.x, pop.bar.windowOrigin.y + pop.anchor.rect.y)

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

    readonly property bool glassChassis: slab.prismRim && slab.prismBevel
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
        SystemStats.users = Math.max(0, SystemStats.users - 1)
        BrightnessService.users = Math.max(0, BrightnessService.users - 1)
        MprisService.users = Math.max(0, MprisService.users - 1)
    }

    GlintPulse { id: panelGlint; active: pop.visible && pop.bar.prismRimOn }
    NumberAnimation { id: openAnim; target: pop; property: "openT"; from: 0; to: 1; duration: Theme.animMs(190); easing.type: Easing.OutCubic }
    NumberAnimation { id: closeAnim; target: pop; property: "openT"; from: pop.openT; to: 0; duration: Theme.animMs(140); easing.type: Easing.InCubic; onFinished: pop.bar.bentoView = "" }
    NumberAnimation { id: slideAnim; target: pop; property: "slideT"; from: 0; to: 1; duration: Theme.animMs(170); easing.type: Easing.OutCubic }
    BentoViews { id: viewsObj; panel: pop }

    HyprlandFocusGrab {
        windows: [pop, pop.bar]
        active: pop.visible && !pop.keyboardOpened && !ControlCenterService.pickingImage
        onCleared: pop.requestClose()
    }

    Shape {                                             // the fused island + slab outline (morph)
        visible: pop.morph
        width: pop.implicitWidth; height: pop.implicitHeight
        preferredRendererType: Shape.CurveRenderer
        opacity: pop.openT
        transform: [
            Scale { origin.y: pop.implicitHeight / 2; yScale: pop.opensUp ? -1 : 1 },
            Scale { origin.x: pop.growAnchorX; origin.y: pop.growAnchorY; xScale: pop.growXScale; yScale: pop.growYScale }
        ]
        ShapePath {
            fillColor: pop.outlineFill
            strokeColor: "transparent"
            PathSvg { path: pop.outline ? pop.outline.fill : "" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: (ShellState.barValue(pop.bar.barId, "border") || "hairline") !== "none" ? Theme.hairline : "transparent"
            strokeWidth: Number(ShellState.barValue(pop.bar.barId, "borderSize") ?? 1)
            PathSvg { path: pop.outline ? pop.outline.stroke : "" }
        }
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

}
