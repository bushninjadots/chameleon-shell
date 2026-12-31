import QtQuick
import qs.services
import "Spring.js" as Spring

// SpringTravel — drives a 0..1 reveal on `target` with components/Spring.js. Progress and velocity live on the target,
// so go(1) during a close (or go(0) during an open) turns the surface around from where it is, at the speed it has.
// The first frames of a surface are its slowest (it is laid out and uploaded then): they count as one normal frame each,
// so the motion starts from the beginning instead of jumping to where the clock says it should be.
// Steps on a FrameAnimation only while moving; lands at once under reduced motion or a motion speed of 0.
QtObject {
    id: root
    required property QtObject target
    property string property: "progress"
    property string velocityProperty: "velocity"
    property real to: 1
    property bool running: false
    property string style: Theme.motionSpring      // the preset's spring (Bouncy: "bouncy"; otherwise its style)
    property real speed: Theme.motionSpeed
    property int ticks: 0
    signal finished()
    onRunningChanged: Ui.moving = Math.max(0, Ui.moving + (root.running ? 1 : -1))
    Component.onDestruction: if (root.running) Ui.moving = Math.max(0, Ui.moving - 1)

    function go(next) {
        root.to = next > 0 ? 1 : 0
        if (Theme.reducedMotion || !(root.speed > 0)) return root.land()
        if (!root.running) root.ticks = 0
        root.running = true
    }
    function stop() { root.running = false }
    function land() {
        root.target[root.property] = root.to
        root.target[root.velocityProperty] = 0
        root.running = false
        root.finished()
    }

    readonly property FrameAnimation driver: FrameAnimation {
        running: root.running
        onTriggered: {
            const dt = Spring.frameStep(frameTime, root.ticks++)
            const r = Spring.travel(root.target[root.property], root.target[root.velocityProperty], root.to, dt, root.style, root.speed)
            if (r.done) root.running = false       // first: what hears that it has landed may send it off again, and that must hold
            root.target[root.velocityProperty] = r.v
            root.target[root.property] = r.p
            if (r.done && !root.running) root.finished()
        }
    }
}
