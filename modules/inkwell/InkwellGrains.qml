import QtQuick
import qs.services

// InkwellGrains — the round cover while the pointer stirs it (InkwellStir): what still lies in place, and the grains that
// fly. It takes InkwellCover's place only for as long as something is loose.
Item {
    id: grains
    required property var art                    // InkwellArt
    required property var stir                   // InkwellStir
    readonly property real cell: Math.max(1.4, grains.width / 126)       // at most 16000 grains
    readonly property int per: Math.max(1, Math.ceil(grains.width / grains.cell))

    component Ink: ShaderEffect {
        anchors.fill: parent
        blending: true
        Accessible.ignored: true
        function px(i) { const m = grains.stir.marks[i]; return Qt.vector4d((m[0] + 1) * width / 2, (m[1] + 1) * height / 2, m[2], m[3]) }
        readonly property var cover: grains.art.texture
        readonly property vector4d m0: px(0)
        readonly property vector4d m1: px(1)
        readonly property vector4d m2: px(2)
        readonly property vector4d m3: px(3)
        readonly property vector4d m4: px(4)
        readonly property vector4d m5: px(5)
        readonly property vector2d res: Qt.vector2d(width, height)
        property real first: 0
        readonly property real cell: grains.cell
        readonly property real per: grains.per
        readonly property real reach: width * (width < 120 ? 0.36 : 0.27)      // the small cover needs a broader touch to show it
        readonly property real time: grains.stir.time
        readonly property real lit: Theme.base.hslLightness > 0.5 ? 0 : 1
    }
    Ink { fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-stir.frag.qsb") }
    Repeater {
        model: Math.ceil(grains.per * grains.per / 8000)
        Ink {
            required property int index
            first: index * 8000
            mesh: GridMesh { resolution: Qt.size(3 * 8000 - 1, 1) }
            vertexShader: Qt.resolvedUrl("../../components/shaders/inkwell-stir.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-dot.frag.qsb")
        }
    }
}
