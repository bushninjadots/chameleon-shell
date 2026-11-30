import QtQuick
import qs.services

// GlintPulse — one-shot prism glint driver (design/master-spec.md §2.4) for shaders/droplet-bevel.frag.
// value runs 0 -> 1 once per trigger() over durationMs (220–300, Theme.animMs, OutCubic) and rests at 0;
// the shader treats 0 and 1 as "no sweep". Only discrete events call trigger() (tile toggle, panel open,
// device connect, phase lock): nothing repeats and nothing runs at rest. Reduced motion or an inactive
// host (hidden surface) skips the sweep and stops one in flight. Holds no Light.users: the light feed
// belongs to the surface that draws the bevel.
QtObject {
    id: root

    property bool active: true
    property int durationMs: 260
    property real value: 0
    readonly property bool running: sweep.running

    signal finished()

    function trigger() {
        if (!root.active || Theme.reducedMotion) { root.reset(); return }
        sweep.restart()
    }

    function reset() {
        sweep.stop()
        root.value = 0
    }

    onActiveChanged: if (!root.active) root.reset()

    property Connections _motion: Connections {
        target: Theme
        function onReducedMotionChanged() { if (Theme.reducedMotion) root.reset() }
    }

    property NumberAnimation _sweep: NumberAnimation {
        id: sweep
        target: root
        property: "value"
        from: 0
        to: 1
        duration: Theme.animMs(Math.max(220, Math.min(300, root.durationMs)))
        easing.type: Easing.OutCubic
        onFinished: {
            root.value = 0
            root.finished()
        }
    }
}
