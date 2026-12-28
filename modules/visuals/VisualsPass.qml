import QtQuick

// VisualsPass — one shader of the visualiser screen (components/shaders/visuals-*), with what all of them read: the sound,
// the clocks and the inks.
ShaderEffect {
    required property var stage                  // VisualsStage
    property string shader: ""
    readonly property var heard: stage.heard
    property real time: heard.time
    property real beat: heard.beat
    property real low: heard.low
    property real loud: heard.loud
    property vector2d box: Qt.vector2d(width, height)
    property color inkA: stage.inks[0]
    property color inkB: stage.inks[1]
    property color inkC: stage.inks[2]
    property vector4d bandsA: Qt.vector4d(heard.bands[0], heard.bands[1], heard.bands[2], heard.bands[3])
    property vector4d bandsB: Qt.vector4d(heard.bands[4], heard.bands[5], heard.bands[6], heard.bands[7])
    property vector4d bandsC: Qt.vector4d(heard.bands[8], heard.bands[9], heard.bands[10], heard.bands[11])
    property var before: stage.memory
    fragmentShader: shader ? Qt.resolvedUrl("../../components/shaders/" + shader + ".frag.qsb") : ""
    Accessible.ignored: true
}
