import QtQuick
import qs.services

// LitEdge — a lit line along one edge of the item it fills (shaders/lit-edge.frag). It opens from the middle when `lit` turns
// on and closes back into it. Nothing is drawn while it is closed; nothing ticks except with music.
Item {
    id: root
    property string edge: "bottom"             // bottom | top | left | right
    property bool lit: false
    property bool urgent: false                // warning colour, striped
    property real strength: 1
    property real thickness: 2
    property real glow: 6
    property real clear: 16                    // px kept dark at each end, so the line stays off the corners
    property color color: Theme.windowLine
    property var bands: null                   // twelve levels 0..1 the glow moves with, as far as `music` (0 = still)
    property real music: 0

    readonly property bool upright: edge === "left" || edge === "right"
    readonly property real run: Math.max(0, (upright ? height : width) - 2 * clear)
    readonly property real deep: thickness + 2 + 6 * glow      // room for the glow at its loudest, both sides
    property real reveal: lit ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
    Behavior on strength { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
    // whole pixels for every thickness: the line starts on the item's outermost pixel and grows outward
    readonly property real start: -(thickness + 3 * glow)                                     // top and left
    readonly property real end: (upright ? width : height) - 2 - 3 * glow                     // bottom and right
    Accessible.ignored: true

    readonly property bool shown: root.reveal > 0.001 && root.run > 8
    readonly property bool gpu: root.GraphicsInfo.api !== GraphicsInfo.Software
    readonly property color ink: root.urgent ? Theme.warning : root.color

    // software renderer fallback: plain crisp line with the same reveal and opacity
    Rectangle {
        visible: root.shown && !root.gpu
        width: root.upright ? root.thickness : root.run * root.reveal
        height: root.upright ? root.run * root.reveal : root.thickness
        x: root.upright ? (root.edge === "left" ? -root.thickness : root.width) : (root.width - width) / 2
        y: root.upright ? (root.height - height) / 2 : (root.edge === "top" ? -root.thickness : root.height)
        opacity: root.strength
        color: root.ink
    }

    Loader {
        active: root.shown && root.gpu
        width: root.upright ? root.deep : root.run
        height: root.upright ? root.run : root.deep
        x: root.upright ? (root.edge === "left" ? root.start : root.end) : root.clear
        y: root.upright ? root.clear : (root.edge === "top" ? root.start : root.end)
        sourceComponent: ShaderEffect {
            opacity: root.strength
            blending: true
            fragmentShader: Qt.resolvedUrl("shaders/lit-edge.frag.qsb")

            function rgba(c, a) { return Qt.vector4d(c.r, c.g, c.b, a) }
            function slot(base) { const b = visible && root.music > 0 ? root.bands : null; return b ? Qt.vector4d(b[base] || 0, b[base + 1] || 0, b[base + 2] || 0, b[base + 3] || 0) : Qt.vector4d(0, 0, 0, 0) }
            property vector2d resolution: Qt.vector2d(width, height)
            property vector4d shape: Qt.vector4d(root.thickness, root.glow, root.reveal, root.upright ? 1 : 0)
            property vector4d mood: Qt.vector4d(root.music, root.urgent ? 1 : 0, 0, 0)
            property vector4d lineColor: rgba(root.ink, 1)
            property vector4d hotColor: Qt.vector4d((root.ink.r + Theme.text.r) / 2, (root.ink.g + Theme.text.g) / 2, (root.ink.b + Theme.text.b) / 2, 1)
            property vector4d bandsA: slot(0)
            property vector4d bandsB: slot(4)
            property vector4d bandsC: slot(8)
        }
    }
}
