import QtQuick
import qs.services

// TextShade — a soft shade behind an item, in the shape of its letters and icons (shaders/text-shade.frag). For text that
// lies straight on a wallpaper or a window: readable over any of them, and without a box. Put it beside the item, before it.
// It is drawn again only when the item changes.
ShaderEffect {
    id: root
    required property Item target
    property real reach: 13
    property real strength: 0.84
    property real lift: 6.5
    property color shade: Theme.base
    readonly property int pad: 15
    readonly property vector2d size: Qt.vector2d(Math.max(1, width), Math.max(1, height))
    readonly property var source: picture
    ShaderEffectSource {
        id: picture
        visible: false
        width: root.width; height: root.height
        sourceItem: root.target
        textureSize: Qt.size(Math.ceil(root.width / 2), Math.ceil(root.height / 2))   // blurred anyway: half size is smoother
        smooth: true
        sourceRect: Qt.rect(-root.pad, -root.pad, root.width, root.height)
    }
    readonly property point origin: {
        root.target.x; root.target.y; root.target.parent.x; root.target.parent.y      // follow it
        return root.target.parent.mapToItem(root.parent, root.target.x, root.target.y)
    }
    x: root.origin.x - pad; y: root.origin.y - pad
    width: root.target.width + 2 * pad; height: root.target.height + 2 * pad
    opacity: root.target.opacity
    visible: root.target.visible && root.target.width > 0 && GraphicsInfo.api !== GraphicsInfo.Software
    fragmentShader: Qt.resolvedUrl("shaders/text-shade.frag.qsb")
    Accessible.ignored: true
}
