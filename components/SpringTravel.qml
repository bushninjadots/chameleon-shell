import QtQuick
import qs.services
import "Spring.js" as Spring

// SpringTravel — drives a 0..1 reveal on `target` with components/Spring.js. Progress and velocity live on the target,
// so go(1) during a close (or go(0) during an open) turns the surface around from where it is, at the speed it has.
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
    signal finished()

    function go(next) {
        root.to = next > 0 ? 1 : 0
        if (Theme.reducedMotion || !(root.speed > 0)) return root.land()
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
            const r = Spring.travel(root.target[root.property], root.target[root.velocityProperty], root.to, frameTime, root.style, root.speed)
            root.target[root.property] = r.p
            root.target[root.velocityProperty] = r.v
            if (r.done) { root.running = false; root.finished() }
        }
    }
}
