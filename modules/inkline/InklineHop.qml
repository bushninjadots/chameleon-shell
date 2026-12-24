import QtQuick
import qs.services

// InklineHop — a splash of ink from one workspace to the next (shaders/inkline-hop.vert).
ShaderEffect {
    id: hop
    property vector4d from: Qt.vector4d(0, 0, 0, 0)
    property vector4d to: Qt.vector4d(0, 0, 0, 0)
    property real t: 1
    property real outward: 1
    visible: hop.t > 0 && hop.t < 1 && GraphicsInfo.api !== GraphicsInfo.Software
    blending: true
    mesh: GridMesh { resolution: Qt.size(3 * 260 - 1, 1) }
    vertexShader: Qt.resolvedUrl("../../components/shaders/inkline-hop.vert.qsb")
    fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-dot.frag.qsb")
    Accessible.ignored: true
    readonly property color inkA: Theme.prismPrimary
    readonly property color textCol: Theme.text
    readonly property real cols: 3 * 260
    readonly property real grain: 2
    function go(a, b) {
        if (Theme.reducedMotion) return
        hop.from = a; hop.to = b
        run.restart()
    }
    NumberAnimation { id: run; target: hop; property: "t"; from: 0; to: 1; duration: Theme.animMs(420); easing.type: Easing.Linear }
}
