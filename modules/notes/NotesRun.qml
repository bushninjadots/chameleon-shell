pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../services/notes/NotesForce.js" as F

// NotesRun — ink on its way along a line of the graph, from dot `a` to dot `b` ({ x, y } on screen), at time t (0..1). Nothing
// without a run.
Item {
    id: run
    property var a: null
    property var b: null
    property real t: 0
    readonly property bool on: !!run.a && !!run.b
    readonly property real dx: run.on ? run.b.x - run.a.x : 0
    readonly property real dy: run.on ? run.b.y - run.a.y : 0
    readonly property real len: Math.max(1, Math.hypot(run.dx, run.dy))
    Accessible.ignored: true
    Repeater {
        model: run.on ? 40 : 0
        Rectangle {
            required property int index
            readonly property real late: 0.45 * F.seed("g" + index)
            readonly property real side: F.seed("s" + index) - 0.5
            readonly property real own: Math.max(0, Math.min(1, (run.t - late) / 0.55))
            readonly property real e: own * own * (3 - 2 * own)
            readonly property real off: Math.sin(own * Math.PI) * side * 18
            visible: own > 0 && own < 1
            width: 1.5; height: 1.5
            color: Theme.signal
            x: run.on ? run.a.x + run.dx * e - run.dy / run.len * off : 0
            y: run.on ? run.a.y + run.dy * e + run.dx / run.len * off : 0
        }
    }
}
