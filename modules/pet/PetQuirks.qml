pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// PetQuirks — real-chameleon habits for Cham, drawn over his body in DeskPet's floor window (same box as PetBody).
// Rocking walk: before each hop he sways back and forth like a leaf in the wind, then goes (rock(then)).
// Independent eyes: each eye scans on its own (one on the bar, one on the room); when a pointer turns up one eye takes
//   it and the other keeps looking about for a moment, then both lock on (scan(): the angles DeskPet's frame loop eases
//   to; l / r: what PetBody shows while the frame loop is asleep).
// Shedding: when his colour changes a lot (new wallpaper or theme), patches of the old skin peel off and fall (shed()).
// Nothing moves under reduced motion.
Item {
    id: q
    required property var pet                  // DeskPet: phys, brain, pointer, framesRunning, tongue
    readonly property bool moving: !Theme.reducedMotion && q.pet.visible
    x: q.pet.phys.x - 40; y: q.pet.phys.y - 46
    width: 80; height: 80
    z: 2

    // ── rocking walk ──
    property real sway: 0                      // px, added to his x
    readonly property real lean: q.sway * 1.6  // degrees
    property var _then: null
    function rock(then) {
        if (!q.moving) { then(); return }
        q._then = then
        if (!rocking.running) rocking.restart()
    }
    SequentialAnimation {
        id: rocking
        NumberAnimation { target: q; property: "sway"; to: 3; duration: Theme.animMs(170); easing.type: Easing.InOutSine }
        NumberAnimation { target: q; property: "sway"; to: -3; duration: Theme.animMs(260); easing.type: Easing.InOutSine }
        NumberAnimation { target: q; property: "sway"; to: 2.5; duration: Theme.animMs(240); easing.type: Easing.InOutSine }
        NumberAnimation { target: q; property: "sway"; to: 0; duration: Theme.animMs(180); easing.type: Easing.InOutSine }
        ScriptAction { script: { const f = q._then; q._then = null; if (f) f() } }
    }

    // ── independent eyes ──
    property real l: 0                         // idle gaze, radians (PetBody while no frame loop runs)
    property real r: 0
    property real seenAt: -1e12                // when the pointer turned up
    readonly property bool awake: ["wander", "curious", "petted"].indexOf(q.pet.brain.state) >= 0
    Behavior on l { enabled: q.moving; NumberAnimation { duration: Theme.animMs(420); easing.type: Easing.InOutCubic } }
    Behavior on r { enabled: q.moving; NumberAnimation { duration: Theme.animMs(520); easing.type: Easing.InOutCubic } }
    Timer {                                    // each eye picks its own next spot, at its own pace
        interval: 1800; repeat: true
        running: q.moving && q.awake
        onTriggered: {
            interval = 1400 + Math.random() * 2400
            if (Math.random() < 0.6) q.l = -Math.PI / 2 + (Math.random() - 0.5) * 2.2     // left eye: mostly up, at the bar
            if (Math.random() < 0.6) q.r = (Math.random() * 2 - 1) * Math.PI                // right eye: anywhere
        }
    }
    Connections { target: q.pet; function onPointerChanged() { if (q.pet.pointer && q.seenAt < Date.now() - 4000) q.seenAt = Date.now() } }
    // the frame loop's eye targets: null = both on the pointer (PetPhysics.eyes as before)
    function scan(pointerAngle) {
        if (!q.moving || q.pet.tongue > 0) return null                       // the tongue fires: both eyes lock on
        if (pointerAngle === null) return [q.l, q.r]
        return Date.now() - q.seenAt < 1300 ? [pointerAngle, q.r] : null     // one eye on it, the other still looking about
    }

    // ── shedding ──
    property color oldSkin: Theme.prismTertiary
    readonly property var flakes: [[24, 34, 11, 20], [37, 28, 12, -15], [50, 33, 10, 35], [20, 46, 12, -30], [31, 41, 13, 10],
                                   [45, 42, 12, -20], [56, 46, 10, 25], [27, 55, 11, 40], [41, 53, 12, -5], [53, 56, 10, 15]]
    function shed(from) { if (q.moving) { q.oldSkin = from; for (let i = 0; i < flakeRep.count; i++) flakeRep.itemAt(i).go() } }
    Repeater {
        id: flakeRep
        model: q.flakes
        Rectangle {
            id: flake
            required property var modelData
            required property int index
            x: modelData[0] - modelData[2] / 2; y: modelData[1] - modelData[2] / 2
            width: modelData[2] * 0.75; height: modelData[2] * 0.6; radius: Theme.radiusMd
            rotation: modelData[3]
            color: q.oldSkin
            border.width: 1; border.color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.25)
            opacity: 0
            property real drop: 0
            transform: Translate { y: flake.drop }
            function go() { peel.restart() }
            SequentialAnimation {
                id: peel
                ScriptAction { script: { flake.drop = 0; flake.opacity = 1 } }
                PauseAnimation { duration: 250 + flake.index * 140 + Math.random() * 200 }
                ParallelAnimation {
                    NumberAnimation { target: flake; property: "drop"; to: 26 + Math.random() * 18; duration: Theme.animMs(700); easing.type: Easing.InQuad }
                    NumberAnimation { target: flake; property: "rotation"; to: flake.modelData[3] + (Math.random() < 0.5 ? -1 : 1) * 160; duration: Theme.animMs(700) }
                    NumberAnimation { target: flake; property: "opacity"; to: 0; duration: Theme.animMs(700); easing.type: Easing.InQuad }
                }
            }
        }
    }
    Component.onCompleted: q.pet.quirks = q
}
