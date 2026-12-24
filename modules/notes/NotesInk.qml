import QtQuick
import qs.services

// NotesInk — one draw of NotesTurn: the values Inkwell's turn shaders ask for (inkwell-turn.*), read from the turn.
ShaderEffect {
    id: ink
    required property var from                   // the NotesTurn
    required property var now                    // the page as it is
    required property var frozen                 // the page as it was
    readonly property var was: ink.from.kind === "hold" || ink.from.kind === "swap" ? ink.frozen : ink.now
    x: ink.from.box.x; y: ink.from.box.y; width: ink.from.box.width; height: ink.from.box.height
    blending: true
    Accessible.ignored: true
    property vector2d offset
    property real block: 0
    property real first: 0
    property real grain: 1
    readonly property var next: ink.now
    readonly property vector4d win: ink.from.win
    readonly property vector2d res: Qt.vector2d(width, height)
    readonly property vector2d origin: Qt.vector2d(ink.from.origin.x - x, ink.from.origin.y - y)
    readonly property real far: Math.max(1, Math.hypot(Math.max(origin.x, width - origin.x), Math.max(origin.y, height - origin.y)))
    readonly property real q: ink.from.q
    readonly property real amp: ink.from.amp
    readonly property real spin: ink.from.spin
    readonly property real time: ink.from.time
    readonly property real disc: 0
    readonly property real eye: 0
    readonly property real lit: Theme.isLight ? 0 : 1
}
