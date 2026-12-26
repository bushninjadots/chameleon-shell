import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components

// BarPopoutOutline — the stage's panel outline (shared popout finish: fill, glow, double-bevel, line) at its drawn box.
PopoutOutline {
    id: outline
    required property var popouts
    required property PopoutGrow grow
    readonly property var fl: grow.flares
    readonly property real far: popouts.isBottom ? grow.y : grow.y + grow.height
    anchors.fill: parent
    line: popouts.line; fillSpec: popouts.panelSpec; solidFill: popouts.panelSpec.start; swell: popouts.swell
    fillPath: grow.svg.fill
    strokePath: grow.svg.stroke
    innerX1: grow.x; innerX2: grow.x + grow.width
    innerStepL: fl.leftShoulder ? fl.leftShoulder.hx - fl.leftShoulder.s : NaN
    innerStepR: fl.rightShoulder ? fl.rightShoulder.hx + fl.rightShoulder.s : NaN
    innerNear: popouts.edgeLine; innerFar: outline.far
    innerCorner: grow.corner; innerChamfer: popouts.chamfered; innerInset: popouts.barBevel
    gradTop: popouts.edgeLine; gradBottom: outline.far

    // liquid glass ends in light at the bar's edge: the panel starts with the same light and lets it go
    readonly property var chassis: popouts.bar && !popouts.bar.bezelMerged && !popouts.detached && !popouts.fillSpec.custom ? popouts.hostBounds.item || popouts.bar.chassis || null : null
    readonly property color carry: chassis && chassis.liquid ? chassis.spectral ? chassis.wash(chassis.sheenB, chassis.shine * 0.6) : Theme.glassSheenTop : "transparent"
    LinearGradient {
        id: carried
        x1: 0; x2: 0
        y1: outline.popouts.edgeLine; y2: outline.popouts.edgeLine + (outline.popouts.isBottom ? -56 : 56)
        GradientStop { position: 0; color: outline.carry }
        GradientStop { position: 1; color: Qt.rgba(outline.carry.r, outline.carry.g, outline.carry.b, 0) }
    }
    ShapePath {
        strokeColor: "transparent"; fillColor: "transparent"
        fillGradient: outline.carry.a > 0 ? carried : null
        PathSvg { path: outline.carry.a > 0 ? outline.fillPath : "" }
    }
}
