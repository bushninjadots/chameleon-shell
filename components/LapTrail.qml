import QtQuick
import QtQuick.Shapes
import qs.services
import "MotionText.js" as MT

// LapTrail (inspiration round 2, R9) — one bright dash runs once around its parent's outline when a long job finishes
// (an agent done, a capture saved). Call play(). Exists on screen only while running (nothing at rest); skipped with
// reduced motion. Signal colour: it marks "look here", which is what signal is for.
Item {
    id: root
    property real stroke: 1.5
    property real segment: 28
    property int durationMs: 420
    property color color: Theme.signal
    readonly property var dash: MT.lapDash(width, height, segment, stroke)

    function play() {
        if (!visible || Theme.animMs(root.durationMs) <= 0 || dash.travel <= 0) return
        runAnim.restart()
    }
    Connections {
        target: Theme
        function onReducedMotionChanged() {
            if (Theme.reducedMotion && runAnim.running) { runAnim.stop(); trailShape.opacity = 0 }
        }
    }

    Shape {
        id: trailShape
        anchors.fill: parent
        visible: runAnim.running
        opacity: 0
        ShapePath {
            id: path
            strokeWidth: root.stroke
            strokeColor: root.color
            fillColor: "transparent"
            strokeStyle: ShapePath.DashLine
            dashPattern: root.dash.pattern
            capStyle: ShapePath.FlatCap
            startX: root.stroke / 2; startY: root.stroke / 2
            PathLine { x: root.width - root.stroke / 2; y: root.stroke / 2 }
            PathLine { x: root.width - root.stroke / 2; y: root.height - root.stroke / 2 }
            PathLine { x: root.stroke / 2; y: root.height - root.stroke / 2 }
            PathLine { x: root.stroke / 2; y: root.stroke / 2 }
        }
    }
    ParallelAnimation {
        id: runAnim
        SequentialAnimation {
            NumberAnimation { target: trailShape; property: "opacity"; from: 0; to: 1; duration: Theme.animMs(70) }
            PauseAnimation { duration: Math.max(0, Theme.animMs(root.durationMs) - Theme.animMs(70) * 2) }
            NumberAnimation { target: trailShape; property: "opacity"; to: 0; duration: Theme.animMs(70) }
        }
        NumberAnimation {
            target: path; property: "dashOffset"
            from: 0; to: -root.dash.travel
            duration: Theme.animMs(root.durationMs)
            easing.type: Easing.InOutSine
        }
    }
}
