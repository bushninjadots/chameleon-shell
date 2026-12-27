import QtQuick

// InkformLetter — one letter cut out of the picture of the screen (shaders/inkform-letter), or the empty place it left.
ShaderEffect {
    id: root
    required property var shot                 // the picture of the screen
    required property point origin             // where the launcher starts on it
    required property size shotSize            // the screen
    required property var from                 // { x, y, w, h, paper } in the launcher
    readonly property color paper: from.paper  // the colour it is written on
    property bool hole: false
    property color ink: "transparent"
    property color tint: "transparent"
    property real soaked: 0                    // 0 as on the screen .. 1 ink
    readonly property real holeOn: hole ? 1 : 0
    readonly property vector4d place: Qt.vector4d((from.x + origin.x) / shotSize.width, (from.y + origin.y) / shotSize.height, from.w / shotSize.width, from.h / shotSize.height)
    fragmentShader: Qt.resolvedUrl("../../components/shaders/inkform-letter.frag.qsb")
    Accessible.ignored: true
}
