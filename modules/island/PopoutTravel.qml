import QtQuick
import qs.services
import "../../components/Spring.js" as Spring

// PopoutTravel — the way of the shared panel from one island to the next. The stage says where the panel belongs (x, w, h); this
// is where it is right now: its two sides and its far edge each run on a spring, the side in front a little faster, so the panel
// stretches towards the next island and draws itself together there. A new place on the way carries on from the speed it has.
// A closed panel has no way to go: it is at its place at once.
QtObject {
    id: travel
    required property var stage
    required property real toX
    required property real toW
    required property real toH
    property real x0: toX
    property real x1: toX + toW
    property real h: toH
    property real v0: 0
    property real v1: 0
    property real vh: 0
    property bool running: false
    property int ticks: 0
    readonly property real x: Math.round(x0)
    readonly property real w: Math.round(x1) - x
    readonly property bool free: stage.reveal > 0.02 && !Theme.reducedMotion && Theme.motionSpeed > 0

    readonly property real lead: 30        // rad/s: 90 % of the way in 130 ms
    readonly property real trail: 25       // and in 155 ms

    onToXChanged: go()
    onToWChanged: go()
    onToHChanged: go()
    onFreeChanged: if (!free) land()
    Component.onCompleted: land()
    function go() {
        if (!free) return land()
        if (!running) ticks = 0
        running = true
    }
    function land() { running = false; x0 = toX; x1 = toX + toW; h = toH; v0 = v1 = vh = 0 }
    function near(at, v, to) { return Math.abs(at - to) < 0.4 && Math.abs(v) < 12 }
    function side(at, v, to, w, dt) { return Spring.step(at, v, to, w * w, 2 * w, dt) }

    readonly property FrameAnimation driver: FrameAnimation {
        running: travel.running
        onTriggered: {
            const t = travel, dt = Spring.frameStep(frameTime, t.ticks++) / Theme.motionSpeed, end = t.toX + t.toW
            const right = t.toX + end > t.x0 + t.x1
            const a = t.side(t.x0, t.v0, t.toX, right ? t.trail : t.lead, dt), b = t.side(t.x1, t.v1, end, right ? t.lead : t.trail, dt)
            const c = t.side(t.h, t.vh, t.toH, t.lead, dt)
            t.v0 = a.v; t.v1 = b.v; t.vh = c.v
            if (t.near(a.x, a.v, t.toX) && t.near(b.x, b.v, end) && t.near(c.x, c.v, t.toH)) return t.land()
            t.x0 = a.x; t.x1 = b.x; t.h = c.x
        }
    }
    onRunningChanged: Ui.moving = Math.max(0, Ui.moving + (running ? 1 : -1))
    Component.onDestruction: if (running) Ui.moving = Math.max(0, Ui.moving - 1)
}
