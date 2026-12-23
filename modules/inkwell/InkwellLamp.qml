import QtQuick
import QtQuick.Shapes
import qs.services

// InkwellLamp — one small mark on the player's back plate, for a choice that holds: a short arc while off, a whole ring while on.
ShapePath {
    id: lamp
    required property var host           // InkwellChassis
    property int nth: 0
    property bool on: false
    readonly property real r: lamp.host.whole ? lamp.host.rc * 0.045 : 0
    readonly property real at: 0.42 + lamp.nth * 0.135
    strokeWidth: Math.max(1, lamp.host.rc * 0.011)
    strokeColor: !lamp.host.whole ? "transparent" : lamp.on ? Theme.nominal : lamp.host.mark
    fillColor: "transparent"
    PathAngleArc { centerX: lamp.host.px(lamp.at, 0.14); centerY: lamp.host.py(lamp.at, 0.14); radiusX: lamp.r; radiusY: lamp.r; startAngle: 120; sweepAngle: lamp.on ? 360 : 250 }
}
