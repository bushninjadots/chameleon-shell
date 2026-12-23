import QtQuick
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
}
