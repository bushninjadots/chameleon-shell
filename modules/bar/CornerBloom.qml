import QtQuick
import qs.services
import qs.components
import "../../components/CornerShapes.js" as Shapes
import "../bento/ControlCenterLayout.js" as LayoutMath

// CornerBloom — a corner piece that opens into its panel (CornerDock). The piece's own edge swells out from the corner until it is
// the panel, its buttons glide off the curve into one row at the edge of the screen, and the page shows below that row; closing
// is the same thing backwards. The page is a window of its own (IslandPopup, the Control Center), which says how large it is and
// when it is open (BloomPage).
Item {
    id: bloom
    required property var pod
    required property var rest          // the piece as it is when closed (CornerShapes.layout)
    required property var cells
    required property var hub
    property var panel: null
    property bool wanted: false
    property bool on: false
    property bool ready: false          // the window has its size: the page may come
    property real t: 0
    property real v: 0
    readonly property bool moving: on && travel.running

    readonly property real edge: rest.m || 0
    readonly property real lip: 8       // between the page and the piece's free edge
    readonly property var row: Shapes.row(rest, cells, hub)
    readonly property real bodyW: Math.max(want.w, row.w)
    property real bodyH: want.h
    property var want: ({ w: 0, h: 0, max: 0 })
    // what comes later (a list of networks), or another panel of this corner, moves the free edges gently. The windows of the pages
    // take the size itself (bodyW): one that changed its size in every frame would flicker
    property real drawnW: bodyW
    Behavior on bodyH { enabled: bloom.t > 0.6 && !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(190); easing.type: Easing.OutCubic } }
    Behavior on drawnW { enabled: bloom.t > 0.6 && !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(190); easing.type: Easing.OutCubic } }
    readonly property bool handing: on && ready && t > 0.6      // open: the next panel takes this one's place
    readonly property var plan: Shapes.bloom(rest, row, drawnW + lip, row.h + bodyH + lip, t)
    // The window is large enough for its panels all the time: a window at the right or bottom edge that changes its size shows its
    // old picture in the wrong place for a moment. (24: a lively spring goes a little past the panel's size)
    readonly property bool holdsCenter: pod.keys.indexOf("bento") >= 0
    readonly property size full: pod.screen ? Qt.size(pod.screen.width, pod.screen.height) : Qt.size(1920, 1080)
    readonly property var span: ({ w: Math.max(rest.w, holdsCenter ? LayoutMath.clampSlabWidth(full.width).panelW + 60 : 440, on ? edge + bodyW + lip + 40 : 0),
                                   h: Math.max(rest.h, full.height * 0.72 + 130, holdsCenter ? 760 + 130 : 0, on ? edge + row.h + want.max + lip + 40 : 0) })
    function read() {
        const p = bloom.panel
        if (p && (p.w !== want.w || p.h !== want.h || p.max !== want.max)) bloom.want = { w: p.w, h: p.h, max: p.max }
    }
    Connections {
        target: bloom.panel
        ignoreUnknownSignals: true
        function onWChanged() { bloom.read() }
        function onHChanged() { bloom.read() }
        function onMaxChanged() { bloom.read() }
    }

    // for the page's window: where it stands in the piece's window, and how much of it the piece uncovers
    function pageX(w) { return pod.isRight ? pod.width - pod.marginX - edge - w : pod.marginX + edge }
    function pageY(h) { return pod.isBottom ? pod.height - pod.marginY - edge - row.h - h : pod.marginY + edge + row.h }
    readonly property real shownW: Math.max(0, Math.min(drawnW, plan.box.w - free))
    readonly property real shownH: Math.max(0, plan.box.h - row.h - free)
    readonly property real free: Math.max(lip, plan.box.cut ? plan.box.cut * 0.5 : (plan.box.r || 0) * 0.3)      // so far in, its corner stays inside the round or cut one
    readonly property real page: Math.max(0, Math.min(1, (t - 0.35) / 0.5))
    readonly property real slide: (pod.isBottom ? 1 : -1) * 22 * (1 - Math.min(1, t))

    function show(p) {
        bloom.panel = p; bloom.wanted = true; bloom.read()
        if (bloom.on) { if (bloom.ready) travel.go(1); return }
        bloom.t = 0; bloom.v = 0; bloom.on = true
        settle.restart(); arrived()
    }
    function hide(p) {
        if (bloom.panel !== p) return       // another panel of this corner has taken its place
        bloom.panel = null; bloom.wanted = false
        travel.go(0)
    }
    function arrived() {
        if (!bloom.on || bloom.ready || pod.width < span.w + pod.marginX + pod.room - 1 || pod.height < span.h + pod.marginY + pod.room - 1) return
        settle.stop(); Qt.callLater(bloom.begin)      // after the page's window has read its place from the new size
    }
    function begin() { if (!bloom.on || bloom.ready) return; bloom.ready = true; if (bloom.wanted) travel.go(1); else { bloom.on = false; bloom.ready = false } }
    Connections { target: bloom.pod; function onWidthChanged() { bloom.arrived() } function onHeightChanged() { bloom.arrived() } }
    // a screen too small for the whole size
    Timer { id: settle; interval: 160; onTriggered: bloom.begin() }
    SpringTravel {
        id: travel; target: bloom; property: "t"; velocityProperty: "v"
        onFinished: if (!bloom.wanted) { bloom.on = false; bloom.ready = false }
    }
}
