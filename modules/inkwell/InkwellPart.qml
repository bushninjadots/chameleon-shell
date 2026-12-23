import QtQuick

// InkwellPart — a stretch of the player's body, u0..u1 along the neck and v0..v1 across it (in dial radii, as in Inkwell.js):
// where the window takes input. Its own file: declared inside InkwellPlayer, the live shell refuses the reload.
Item {
    id: part
    required property var host
    property real u0; property real u1; property real v0; property real v1
    x: part.host.cx + (part.host.flip ? -part.u1 : part.u0) * part.host.rc
    y: part.host.cy + (part.host.vs > 0 ? part.v0 : -part.v1) * part.host.rc
    width: part.host.cut > 0.5 ? (part.u1 - part.u0) * part.host.rc : 0
    height: (part.v1 - part.v0) * part.host.rc
}
