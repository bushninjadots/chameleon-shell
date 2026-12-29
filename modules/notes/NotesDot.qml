import QtQuick
import qs.services
import "../../services/notes/NotesForce.js" as F

// NotesDot — one note in the graph: a dot, a to-do a ring, a few loose grains around it. x, y is its middle. The open one has a second
// ring; pointed at or open it takes the accent.
Item {
    id: dot
    property real r: 3
    property bool todo: false
    property bool open: false
    property bool hot: false
    property real seed: 0                        // 0: no grains (a very full graph)
    property color ink: Theme.base
    readonly property color tone: dot.open || dot.hot ? Theme.signal : Theme.text
    Repeater {
        model: dot.seed > 0 ? 8 : 0
        Rectangle {
            required property int index
            readonly property real a: F.seed("a" + index + dot.seed) * 6.283
            readonly property real d: 5 + 13 * Math.pow(F.seed("d" + index + dot.seed), 1.6)
            x: Math.cos(a) * d * dot.r / 4.6; y: Math.sin(a) * d * dot.r / 4.6
            width: 1; height: 1
            color: dot.tone
            opacity: 0.12 + 0.4 * F.seed("o" + index + dot.seed)
        }
    }
    Rectangle { x: -width / 2; y: -width / 2; width: 2 * (dot.r + 1.4); height: width; radius: width / 2; antialiasing: true; color: dot.ink }        // lines end before it
    Rectangle {
        x: -width / 2; y: -width / 2; width: 2 * dot.r; height: width; radius: width / 2
        antialiasing: true
        color: dot.todo ? "transparent" : dot.tone
        border.width: dot.todo ? 1.5 : 0
        border.color: dot.tone
    }
    Rectangle { visible: dot.open; x: -width / 2; y: -width / 2; width: 2 * (dot.r + 5); height: width; radius: width / 2; antialiasing: true; color: "transparent"; border.width: 1; border.color: dot.tone; opacity: 0.75 }
}
