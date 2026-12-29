import QtQuick
import qs.services
import "Visuals.js" as V

// VisualsLayer — one look, over black. The stage keeps two, so one can fade into the next.
Item {
    id: face
    required property var stage
    property string look: ""
    readonly property var kind: V.look(face.look)
    Rectangle { anchors.fill: parent; color: "black" }
    VisualsPass {
        anchors.fill: parent
        visible: face.look !== "" && !face.kind.grains && !face.kind.item
        stage: face.stage
        shader: visible ? "visuals-" + face.kind.id : ""
    }
    Loader { anchors.fill: parent; active: face.kind.item === true && face.look !== ""; sourceComponent: SkullLook { stage: face.stage } }
    Repeater {
        model: face.kind.grains === true ? 3 : 0
        VisualsPass {
            id: sheet
            required property int index
            readonly property int part: 9000     // grains in one mesh
            readonly property int grains: Math.round(sheet.part * InkLevel.share)
            property real cols: 3 * sheet.grains
            property real first: sheet.index * sheet.grains
            anchors.fill: parent
            stage: face.stage
            before: null
            mesh: GridMesh { resolution: Qt.size(3 * sheet.grains - 1, 1) }
            vertexShader: Qt.resolvedUrl("../../components/shaders/visuals-storm.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../components/shaders/notch-storm.frag.qsb")
        }
    }
}
