import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellStir — the pointer in the cover's ink: the last places it touched, as six marks that fade. InkwellGrains draws
// what they loosen. The marks lie on the record, so they turn with it (InkwellPlatter), and a pointer that rests on a
// turning record leaves a wake. Under a pointer that rests on a still one the cover heals, and the frames end.
Item {
    id: stir
    required property var host
    visible: false
    property var marks: I.noMarks()              // [x, y, strength, direction], in the cover's radii from its middle
    property bool busy: false
    property bool over: false
    property point at                            // the pointer, not turned
    property real time: 0
    property bool _moved: false
    property real _due: 0

    function touch(x, y) {
        stir.over = Math.hypot(x, y) < 1.12
        stir.at = Qt.point(x, y)
        stir._moved = true
        if (stir.over && stir.host.animate && !InkLevel.off) stir.busy = true
    }
    function leave() { stir.over = false }
    function step(dt) {
        stir.time += dt
        const feed = stir.over && (stir._moved || stir.host.platter.moving)
        stir.marks = I.stirred(stir.marks, feed ? I.turnedBack(stir.at.x, stir.at.y, stir.host.platter.angle) : null, dt)
        stir._moved = false
        stir.busy = feed || stir.marks.some(m => m[2] > 0)
    }
    Connections {
        target: stir.host
        function onAnimateChanged() { if (!stir.host.animate) { stir.marks = I.noMarks(); stir.busy = false } }
    }
    FrameAnimation {
        running: stir.host.animate && stir.host.shown && stir.busy
        onTriggered: {
            stir._due += Math.min(0.05, frameTime)
            if (stir._due < 0.0145) return               // 60 pictures a second are enough
            const dt = stir._due
            stir._due = 0
            stir.step(dt)
        }
    }
}
