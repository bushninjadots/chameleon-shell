pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.bento
import "bento/BentoLogic.js" as BentoLogic
import "bento/ControlCenterLayout.js" as LayoutMath

// BentoControlCenter — center-notch morphed PopupWindow hosting BentoSlab (3-Bay Cockpit Slab).
PopupWindow {
    id: pop
    required property var bar

    readonly property string view: pop.bar.bentoView
    readonly property bool opensUp: pop.bar.isBottom
    readonly property bool cockpit: (ShellState.bar(pop.bar.barId).shape || "") === "notch"
    readonly property var slabSize: LayoutMath.clampSlabWidth(pop.bar.width)
    readonly property bool twoCol: pop.slabSize.twoCol
    readonly property real panelW: pop.slabSize.panelW
    readonly property real maxH: 520
    readonly property bool centerAnchored: !pop.opensUp && Math.abs(pop.bar.bentoAnchorX - pop.bar.width / 2) < 140
    // island morph: away from the centre notch the slab grows out of its opener island through a neck (IslandNeck)
    readonly property real hostEdge: pop.bar.barH === undefined ? -1
        : Math.max(((pop.bar.isRuler || pop.bar.attach === "flush") ? 0 : pop.bar.inset) + pop.bar.barH, pop.bar.bezelMerged ? (pop.opensUp ? ShellState.bezelRimBottom : ShellState.bezelRimTop) : 0)
    readonly property bool morph: !pop.centerAnchored && pop.hostEdge >= 0
    readonly property real gap: pop.centerAnchored ? 0 : pop.morph ? 8 : 6
    readonly property real neckW: Math.min(Math.max(32, pop.bar.bentoAnchorW || 48), pop.panelW - 40)
    readonly property int drillBayIndex: LayoutMath.findCardBay(ControlCenterService.bays, "controls")
    readonly property alias boxItem: slab
    readonly property point prismOrigin: Qt.point(pop.bar.windowOrigin.x + pop.anchor.rect.x, pop.bar.windowOrigin.y + pop.anchor.rect.y)

    property string pwTargetSsid: ""
    property string prevView: ""
    property string _lastView: ""
    property real slideT: 1
    property int slideDir: 1
    readonly property bool sliding: slideAnim.running
    property real openT: Theme.reducedMotion ? 1 : 0
    property bool closing: false
    property bool editLayout: false
    property int textFocusCount: 0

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

    implicitWidth: pop.panelW
    implicitHeight: slab.height + pop.gap
    color: "transparent"
    visible: true

    anchor {
        window: pop.bar
        rect.x: pop.centerAnchored
            ? Math.round((pop.bar.width - pop.panelW) / 2)
            : Math.round(Math.max(12, Math.min(pop.bar.width - pop.panelW - 12, pop.bar.bentoAnchorX - pop.panelW / 2)))
        rect.y: pop.morph ? (pop.opensUp ? pop.bar.height - pop.hostEdge - pop.implicitHeight : pop.hostEdge)
              : pop.opensUp ? -pop.implicitHeight + 2 : pop.bar.implicitHeight - (pop.centerAnchored ? 1 : 2)
    }

    function registerTextFocus(on) { pop.textFocusCount = Math.max(0, pop.textFocusCount + (on ? 1 : -1)) }
    function openSubView(v) { pop.editLayout = false; pop.bar.openBento(v) }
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
        if (action === "toggle-net") NetworkService.setWifi(!NetworkService.wifiOn)
        else if (action === "toggle-bt") NetworkService.setBt(!NetworkService.btOn)
        else if (action === "toggle-dnd") NotificationService.setDnd(!NotificationService.dnd)
        else if (action === "toggle-glass") {
            const scope = ShellState.sourceOf(pop.bar.barId, "", "prismRim") === "bar" ? "bars." + pop.bar.barId : "global"
            ShellState.set("geometry", scope + ".prismRim", !(ShellState.barValue(pop.bar.barId, "prismRim") === true))
        } else if (action.indexOf("view-") === 0) pop.openSubView(action.slice(5))
        else if (action === "play-pause") MprisService.togglePlay()
        if (action.indexOf("toggle-") === 0) pop.changed()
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
        panelGlint.trigger()
        if (Theme.reducedMotion) { slideAnim.stop(); pop.slideT = 1 } else slideAnim.restart()
    }
    Component.onCompleted: {
        SystemStats.users++; BrightnessService.users++; MprisService.users++
        NetworkService.refreshStatus()
        pop._lastView = pop.view
        if (!Theme.reducedMotion) openAnim.restart()
        else pop.openT = 1
        Qt.callLater(reveal.play)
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
        active: pop.visible && !ControlCenterService.pickingImage
        onCleared: pop.requestClose()
    }

    IslandNeck {
        visible: pop.morph
        readonly property real cx: Math.max(pop.neckW / 2 + 12, Math.min(pop.width - pop.neckW / 2 - 12, pop.bar.bentoAnchorX - pop.anchor.rect.x))
        y: pop.opensUp ? slab.height : 0
        width: pop.width; height: pop.gap
        x1: cx - pop.neckW / 2; x2: cx + pop.neckW / 2
        flip: pop.opensUp
        fillColor: slab.fillColor
        strokeColor: slab.lineColor
        strokeWidth: slab.lineBorder ? slab.borderSize : 0
        opacity: pop.openT
        z: 1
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
        y: pop.opensUp ? 0 : pop.gap
        opacity: pop.openT
        transform: [
            Scale { origin.x: slab.width / 2; origin.y: pop.opensUp ? slab.height : 0; xScale: 0.94 + 0.06 * pop.openT; yScale: 0.94 + 0.06 * pop.openT },
            Translate { y: (pop.opensUp ? 8 : -8) * (1 - pop.openT) }
        ]
    }

    // the panel materialises as a dot-matrix sweep from the bar edge it opens from (inspiration R4)
    PixelReveal { id: reveal; x: slab.x; y: slab.y; width: slab.width; height: slab.height; z: 10; cut: Math.max(slab.radius, slab.chamfer); fromTop: !pop.opensUp }
}
