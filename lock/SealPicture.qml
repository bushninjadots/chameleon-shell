// SealPicture — one picture in ink (the time, or a finger for the reader), sampled from hidden items: `now` as grains,
// turning from `before` when the minute changes. Once the ink has settled the lock shows the real thing; loose grains stay.
import QtQuick

Item {
    id: root
    required property InkSeal seal
    required property var look           // the lock root's colours
    required property var place          // Seal.js layout()
    required property rect area          // the picture's box on this screen
    required property Item now
    property Item before: now
    property real show: 1
    property real sharpness: seal.sharp
    property vector2d ptr: Qt.vector2d(-999, -999)
    property real ptrK: 0
    readonly property int limit: 14000
    readonly property size texSize: Qt.size(Math.max(2, Math.ceil(area.width * 2)), Math.max(2, Math.ceil(area.height * 2)))

    ShaderEffectSource { id: nowTex; width: 1; height: 1; visible: false; sourceItem: root.now; hideSource: true; textureSize: root.texSize }
    ShaderEffectSource { id: wasTex; width: 1; height: 1; visible: false; sourceItem: root.before; hideSource: true; textureSize: root.texSize }
    Repeater {
        model: 2                                // a mesh holds half the grains (components/shaders/grain.glsl)
        ShaderEffect {
            required property int index
            anchors.fill: parent
            visible: root.show > 0.004 && root.area.width > 1
            blending: true
            mesh: GridMesh { resolution: Qt.size(3 * root.limit / 2 - 1, 1) }
            vertexShader: Qt.resolvedUrl("inkseal-clock.vert.qsb")
            fragmentShader: Qt.resolvedUrl("inkwell-dot.frag.qsb")
            readonly property var pic: nowTex
            readonly property var was: wasTex
            // coarser when the box would need more grains than there are
            readonly property real cell: Math.max(1.6, Math.sqrt(root.area.width * root.area.height / root.limit) * 1.01)
            readonly property vector4d box: Qt.vector4d(root.area.x, root.area.y, root.area.width, root.area.height)
            readonly property color textCol: root.look.cText
            readonly property color signalCol: root.look.cSignal
            readonly property color warnCol: root.look.cWarn
            readonly property vector2d res: Qt.vector2d(width, height)
            readonly property vector2d grid: Qt.vector2d(Math.floor(root.area.width / cell), Math.floor(root.area.height / cell))
            readonly property vector2d centre: Qt.vector2d(root.place.cx, root.place.cy)
            readonly property vector2d ptr: root.ptr
            readonly property real cols: 3 * root.limit / 2
            readonly property real first: index * root.limit / 2
            readonly property real radius: root.place.r
            readonly property real grain: cell * 1.12
            readonly property real form: root.seal.form
            readonly property real swap: root.seal.swap
            readonly property real show: root.show
            readonly property real scatter: root.seal.scatter
            readonly property real bad: root.seal.bad
            readonly property real sharp: root.sharpness
            readonly property real rest: root.seal.rest
            readonly property real ptrK: root.ptrK
            readonly property real q: root.seal.q
            readonly property real ph: root.seal.ph
            readonly property real kind: root.seal.kind
            readonly property real light: root.look.cBase.hslLightness > 0.5 ? 1 : 0
        }
    }
}
