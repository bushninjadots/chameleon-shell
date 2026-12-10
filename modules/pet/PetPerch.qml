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
    property bool hamster: false            // run on the prism instead of just hanging: it rolls under his feet
    property bool wheeling: false
    property int laps: 0
    property int dir: 1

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
        running: ((trip.running || drop.running) && !root.hanging || root.wheeling) && !root.reduced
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
        ScriptAction { script: { root.hanging = true; if (root.hamster && Ui.prismItem) root.startWheel(); else { root.swingV = 50 * root.turn; hang.start() } } }
    }
    SequentialAnimation { id: hang; PauseAnimation { duration: 30000 } ScriptAction { script: drop.start() } }
    SequentialAnimation {
        id: drop
        ScriptAction { script: root.hanging = false }
        ParallelAnimation {                    // let go: flips upright on the way down
            NumberAnimation { target: root; property: "py"; to: root.floorY; duration: Theme.animMs(620); easing.type: Easing.InQuad }
            NumberAnimation { target: root; property: "rot"; to: 360 * root.turn; duration: Theme.animMs(620); easing.type: Easing.InOutCubic }
            NumberAnimation { target: root; property: "swing"; to: 0; duration: Theme.animMs(200) }
        }
        ScriptAction { script: root.finished(root.hangX) }
    }

    // hamster: runs in place under the prism; every stride-burst it rolls one face, faster and faster, then he is
    // dizzy (eyes spinning, wobbling) and lets go. The prism goes back to its home face by itself (its home timer).
    function startWheel() {
        root.dir = Math.random() < 0.5 ? -1 : 1
        root.laps = 5 + Math.floor(Math.random() * 4)
        root.wheeling = true
        wheel.interval = 1300
        wheel.start()
    }
    Timer {
        id: wheel
        repeat: true
        onTriggered: {
            const p = Ui.prismItem
            if (p && p.roll) p.roll(root.dir)
            root.swing = -8 * root.dir         // leans into the run
            if (--root.laps <= 0) { stop(); root.wheeling = false; dizzy.start(); return }
            interval = Math.max(320, interval * 0.78)
        }
    }
    SequentialAnimation {
        id: dizzy
        ParallelAnimation {
            NumberAnimation { target: root; property: "look"; from: 0; to: Math.PI * 8; duration: Theme.animMs(1600); easing.type: Easing.OutCubic }
            SequentialAnimation {
                loops: 3
                NumberAnimation { target: root; property: "swing"; to: 14; duration: Theme.animMs(260); easing.type: Easing.InOutSine }
                NumberAnimation { target: root; property: "swing"; to: -14; duration: Theme.animMs(260); easing.type: Easing.InOutSine }
            }
        }
        PauseAnimation { duration: 300 }
        ScriptAction { script: drop.start() }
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
        enabled: root.hanging && !root.wheeling && !dizzy.running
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
