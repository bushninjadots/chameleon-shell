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
    property real faint: 0                     // how see-through a part may be and still get none (a chart's fill would make a box)
    property color shade: Theme.base
    property color ink: Theme.text
    property var behind: picture                 // a picture of what lies behind `field`: the shade takes its colour and its strength from it
    property var sharp: picture                // the same picture to the pixel; sharpView: `field` in it (x, y, w, h, 0..1)
    property vector4d sharpView: Qt.vector4d(0, 0, 1, 1)
    property Item field: null
    property point shift: Qt.point(0, 0)       // where this item's parent lies in `field`
    property point cast: Qt.point(0, 0)        // how far beside the letters the shade falls
    property int pad: 15                       // room around the target; more for one that draws past its edges
    property real parting: 0                   // 1: the mouse parts it (services/ShadowLight.qml); seat: the parent's place in the global layout
    property point seat: Qt.point(0, 0)
    readonly property vector2d at: Qt.vector2d(seat.x + x, seat.y + y)
    property real drift: parting > 0 ? ShadowLight.drift : 0
    property matrix4x4 holesA: parting > 0 ? ShadowLight.holesA : Qt.matrix4x4()
    property matrix4x4 holesB: parting > 0 ? ShadowLight.holesB : Qt.matrix4x4()
    readonly property vector2d size: Qt.vector2d(Math.max(1, width), Math.max(1, height))
    readonly property var source: picture
    readonly property real behindOn: root.field ? 1 : 0
    readonly property vector4d place: root.field ? Qt.vector4d((root.x + root.shift.x) / root.field.width, (root.y + root.shift.y) / root.field.height, root.width / root.field.width, root.height / root.field.height) : Qt.vector4d(0, 0, 1, 1)
    readonly property vector4d sharpPlace: Qt.vector4d(root.sharpView.x + root.place.x * root.sharpView.z, root.sharpView.y + root.place.y * root.sharpView.w, root.place.z * root.sharpView.z, root.place.w * root.sharpView.w)
    ShaderEffectSource {
        id: picture
        visible: false
        width: root.width; height: root.height
        sourceItem: root.target
        textureSize: { const k = root.reach < 4 ? 1 : 2; return Qt.size(Math.ceil(root.width / k), Math.ceil(root.height / k)) }   // blurred anyway: half size is smoother
        smooth: true
        sourceRect: Qt.rect(-root.pad, -root.pad, root.width, root.height)
    }
    readonly property point origin: {
        root.target.x; root.target.y; root.target.parent.x; root.target.parent.y      // follow it
        return root.target.parent.mapToItem(root.parent, root.target.x, root.target.y)
    }
    x: root.origin.x - pad + cast.x; y: root.origin.y - pad + cast.y
    width: root.target.width + 2 * pad; height: root.target.height + 2 * pad
    opacity: root.target.opacity
    visible: root.target.visible && root.target.width > 0 && GraphicsInfo.api !== GraphicsInfo.Software
    fragmentShader: Qt.resolvedUrl("shaders/text-shade.frag.qsb") + "?v=6"
    Accessible.ignored: true
}
