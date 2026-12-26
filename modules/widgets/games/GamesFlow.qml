pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// GamesFlow — one cover as grains (shaders/games-ink.vert), out of the rectangle where it stood and into its new one.
Item {
    id: flow
    required property var ink
    required property bool leaves                // it was the large one
    property var trip: null
    readonly property bool on: ink.busy && trip !== null
    readonly property bool wide: ink.host.style === "picture"
    readonly property var game: on ? GameLibrary.byId(trip.id) : null
    readonly property rect from: on ? _rect(trip.from || trip.into) : Qt.rect(0, 0, 1, 1)
    readonly property rect into: on ? _rect(trip.into || trip.from) : Qt.rect(0, 0, 1, 1)
    readonly property bool loading: on && (first.loading || last.loading)
    readonly property int part: 8000             // grains of one mesh; two meshes are a block (shaders/grain.glsl)
    readonly property rect large: leaves ? from : into
    readonly property real cell: Math.max(1, Math.sqrt(large.width * large.height / (part * (wide ? 4 : 2) * InkLevel.share)))
    readonly property size grid: Qt.size(Math.max(1, Math.floor(large.width / cell)), Math.max(1, Math.floor(large.height / cell)))
    readonly property real dpr: Math.min(2, Math.max(1, Screen.devicePixelRatio))
    function _rect(r) { return Qt.rect(r.x, r.y, r.w, r.h) }

    GamesPicture { id: first; visible: flow.on; width: flow.from.width; height: flow.from.height; game: flow.game; wide: flow.wide && flow.leaves }
    GamesPicture { id: last; visible: flow.on; width: flow.into.width; height: flow.into.height; game: flow.game; wide: flow.wide && !flow.leaves }
    ShaderEffectSource { id: wasTex; width: 1; height: 1; visible: false; sourceItem: flow.on ? first : null; hideSource: flow.on; textureSize: Qt.size(Math.ceil(first.width * flow.dpr), Math.ceil(first.height * flow.dpr)) }
    ShaderEffectSource { id: nextTex; width: 1; height: 1; visible: false; sourceItem: flow.on ? last : null; hideSource: flow.on; textureSize: Qt.size(Math.ceil(last.width * flow.dpr), Math.ceil(last.height * flow.dpr)) }
    Repeater {
        model: flow.on ? Math.ceil(flow.grid.width * flow.grid.height / flow.part) : 0
        ShaderEffect {
            required property int index
            anchors.fill: parent
            blending: true
            Accessible.ignored: true
            readonly property var was: wasTex
            readonly property var next: nextTex
            readonly property vector4d from: Qt.vector4d(flow.from.x, flow.from.y, flow.from.width, flow.from.height)
            readonly property vector4d into: Qt.vector4d(flow.into.x, flow.into.y, flow.into.width, flow.into.height)
            readonly property vector2d grid: Qt.vector2d(flow.grid.width, flow.grid.height)
            readonly property real block: Math.floor(index / 2)
            readonly property real first: index % 2 * flow.part
            readonly property real q: flow.ink.q
            readonly property real time: flow.ink.time
            readonly property real amp: 26
            readonly property real fade: !flow.trip ? 0 : !flow.trip.into ? 1 : !flow.trip.from ? -1 : 0
            mesh: GridMesh { resolution: Qt.size(3 * flow.part - 1, 1) }
            vertexShader: Qt.resolvedUrl("../../../components/shaders/games-ink.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../../components/shaders/inkwell-dot.frag.qsb")
        }
    }
}
