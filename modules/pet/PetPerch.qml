pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// PetPerch — Cham's trip up to the prism island (chameleon-til): he walks to the nearer screen edge, climbs it, crawls
// along under the top bar, hangs under the prism by his feet (swinging when it rolls, glancing up at it), then lets go
// and drops back to the floor. A click-through full-screen layer (mask: Region {}) that exists only for the trip.
// Reduced motion: he simply appears under the prism and leaves again. Emits finished(landX), screen coordinates.
PanelWindow {
    id: root
    required property real startX          // his centre on the floor, screen-local
    required property real floorY
    required property var prismRect         // { x, y, w, h }, screen-local
    property color skinColor: Theme.prismTertiary
    readonly property bool reduced: Theme.reducedMotion
    signal finished(real landX)

    readonly property real sw: screen ? screen.width : 1920
    readonly property bool leftSide: startX < sw / 2
    readonly property real edgeX: leftSide ? 26 : sw - 26                 // feet on the screen edge
    readonly property real hangX: prismRect.x + prismRect.w / 2
    readonly property real hangY: prismRect.y + prismRect.h + 26          // feet on the prism's lower edge
    readonly property real turn: leftSide ? 1 : -1
    function travel(d) { return Theme.animMs(Math.max(260, Math.abs(d) / 380 * 1000)) }   // ~380 px/s

    property real px: startX
    property real py: floorY
    property real rot: 0
    property real swing: 0
    property real swingV: 0
    property real look: 0
    property real gait: 0
    property bool hanging: false

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "chameleon-pet-perch"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
        id: actor
        x: root.px - 40; y: root.py - 46          // PetBody's centre is (40, 46); its feet are at y 66
        width: 80; height: 80
        opacity: 0
        transform: [
            Translate { y: -Math.abs(Math.sin(root.gait)) * 2 },                    // a step's bob, along his own "up"
            Rotation { origin.x: 40; origin.y: 66; angle: root.swing },            // swings from his feet
            Rotation { origin.x: 40; origin.y: 46; angle: root.rot }
        ]
        PetBody {
            skinColor: root.skinColor
            eyeL: root.look; eyeR: root.look + 0.6
        }
    }

    NumberAnimation on gait {
        from: 0; to: Math.PI * 2; duration: 380; loops: Animation.Infinite
        running: trip.running && !root.hanging && !root.reduced
    }
    SequentialAnimation {
        id: trip
        running: !root.reduced
        NumberAnimation { target: actor; property: "opacity"; to: 1; duration: Theme.animMs(120) }
        NumberAnimation { target: root; property: "px"; to: root.edgeX; duration: root.travel(root.startX - root.edgeX); easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "rot"; to: 90 * root.turn; duration: Theme.animMs(240); easing.type: Easing.OutBack }
        NumberAnimation { target: root; property: "py"; to: root.hangY; duration: root.travel(root.floorY - root.hangY); easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "rot"; to: 180 * root.turn; duration: Theme.animMs(240); easing.type: Easing.OutBack }
        NumberAnimation { target: root; property: "px"; to: root.hangX; duration: root.travel(root.edgeX - root.hangX); easing.type: Easing.InOutSine }
        ScriptAction { script: { root.hanging = true; root.swingV = 50 * root.turn } }
        PauseAnimation { duration: 30000 }
        ScriptAction { script: root.hanging = false }
        ParallelAnimation {                    // let go: flips upright on the way down
            NumberAnimation { target: root; property: "py"; to: root.floorY; duration: Theme.animMs(620); easing.type: Easing.InQuad }
            NumberAnimation { target: root; property: "rot"; to: 360 * root.turn; duration: Theme.animMs(620); easing.type: Easing.InOutCubic }
            NumberAnimation { target: root; property: "swing"; to: 0; duration: Theme.animMs(200) }
        }
        ScriptAction { script: root.finished(root.hangX) }
    }
    SequentialAnimation {
        running: root.reduced
        ScriptAction { script: { root.px = root.hangX; root.py = root.hangY; root.rot = 180; root.hanging = true } }
        NumberAnimation { target: actor; property: "opacity"; to: 1; duration: Theme.animMs(300) }
        PauseAnimation { duration: 20000 }
        NumberAnimation { target: actor; property: "opacity"; to: 0; duration: Theme.animMs(300) }
        ScriptAction { script: root.finished(root.startX) }
    }

    // hanging: a damped swing from his feet, kicked whenever the prism rolls
    FrameAnimation {
        running: root.hanging && !root.reduced && (Math.abs(root.swing) > 0.05 || Math.abs(root.swingV) > 0.05)
        onTriggered: {
            const dt = Math.min(0.05, frameTime)
            root.swingV += (-30 * root.swing - 2.2 * root.swingV) * dt
            root.swing += root.swingV * dt
        }
    }
    Connections {
        target: Ui
        enabled: root.hanging
        function onPrismRollsChanged() {
            if (!root.reduced) root.swingV += (Math.random() < 0.5 ? -1 : 1) * 90
            root.look = Math.PI / 2            // upside down, "down" in his own frame is up at the prism
            glance.restart()
        }
    }
    Timer { id: glance; interval: 1400; onTriggered: root.look = (Math.random() * 2 - 1) * Math.PI }
    Timer {                                    // eyes wander while he hangs about
        interval: 2200; repeat: true
        running: root.hanging && !root.reduced
        onTriggered: if (!glance.running) root.look = (Math.random() * 2 - 1) * Math.PI
    }
}
