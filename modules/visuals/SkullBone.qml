import QtQuick

// SkullBone — a bone of the Skull look: its drawing on its relief, as a mesh that turns (visuals-skull-bone.vert).
SkullPart {
    required property var art
    required property var relief
    readonly property real unit: 0.592           // units in a pixel of the drawings
    readonly property real deep: 330             // units from the relief's black to its red; the bones are 513 deep, less looks as round
    anchors.fill: parent
    stage: look.stage
    visible: look.ready
    mesh: GridMesh { resolution: Qt.size(150, 150) }
    vertexShader: Qt.resolvedUrl("../../components/shaders/visuals-skull-bone.vert.qsb")
    shader: "visuals-skull-bone"
}
