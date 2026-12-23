import QtQuick
import qs.services

// NotesSmoke — what the page of notes lies on: black smoke, solid under the words, loose grains at the edge (shaders/notes-smoke.frag).
// It never moves. Without a GPU: one plain dark sheet.
Item {
    id: smoke
    property real edge: 48                       // how wide the loose edge is
    readonly property color ink: Theme.isLight ? Theme.base : Qt.darker(Theme.base, 1.7)
    readonly property bool plain: GraphicsInfo.api === GraphicsInfo.Software
    ShaderEffect {
        anchors.fill: parent
        visible: !smoke.plain
        blending: true
        readonly property color ink: smoke.ink
        readonly property vector2d res: Qt.vector2d(Math.max(1, width), Math.max(1, height))
        readonly property real edge: smoke.edge
        readonly property real fine: Math.min(1.5, Math.max(1, Screen.devicePixelRatio))
        readonly property real lit: Theme.isLight ? 0 : 1
        fragmentShader: Qt.resolvedUrl("../../components/shaders/notes-smoke.frag.qsb")
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 16
        visible: smoke.plain
        radius: Theme.corner(14)
        color: smoke.ink
    }
}
