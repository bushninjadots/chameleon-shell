import QtQuick
import QtQuick.Shapes
import qs.services

// DropletBevel — optical-glass droplet-lens bevel (design/master-spec.md §2.3, Specular/Fresnel mode).
// Fills `path` (the container's outline, e.g. AdaptiveContainer.pathFor(0)) into a mask layer and
// shaders/droplet-bevel.frag shades an inner bevelWidth band lit by Light.lightPos; the interior stays flat.
// The mask clips the band to the real outline (notches, skew); radius / chamfer shape the lens profile.
// `glint` is a GlintPulse value (0 = at rest). Uniforms only change with the light, the glint or the theme,
// so a resting bevel adds no frames. Holds Light.users while drawing; `windowOrigin` as in PrismRim.
Item {
    id: root

    property string path: ""
    property point windowOrigin: Qt.point(0, 0)
    property bool active: visible
    property real radius: 0
    property real chamfer: 0
    property real bevelWidth: 6
    property real strength: 0.7
    property real glint: 0
    property color tint: Theme.text
    property color shade: Theme.base

    readonly property bool drawing: active && visible && !!Window.window && Window.window.visible && path !== "" && width > 0 && height > 0
    property bool _held: false

    Accessible.ignored: true

    function _origin() {
        const p = root.mapToItem(null, 0, 0)
        return Qt.point(root.windowOrigin.x + p.x, root.windowOrigin.y + p.y)
    }
    function _hold(on) {
        if (on && !_held) { Light.users++; _held = true }
        else if (!on && _held) { Light.users = Math.max(0, Light.users - 1); _held = false }
    }
    onDrawingChanged: _hold(drawing)
    Component.onCompleted: _hold(drawing)
    Component.onDestruction: _hold(false)

    Shape {
        anchors.fill: parent
        visible: root.drawing
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: root.drawing
        layer.smooth: true
        layer.effect: ShaderEffect {
            readonly property vector2d itemSize: Qt.vector2d(root.width, root.height)
            readonly property vector2d lightLocal: {
                // dependencies: re-map when this item moves or resizes, not only when the light moves
                const deps = [root.x, root.y, root.width, root.height, root.windowOrigin]
                const o = deps && root._origin()
                return Qt.vector2d(Light.lightPos.x - o.x, Light.lightPos.y - o.y)
            }
            // the shader blends straight sRGB: always hand it opaque colours
            readonly property color tint: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 1)
            readonly property color shade: Qt.rgba(root.shade.r, root.shade.g, root.shade.b, 1)
            readonly property real radius: Math.max(0, root.radius)
            readonly property real chamfer: Math.max(0, root.chamfer)
            readonly property real bevelWidth: Math.max(1, root.bevelWidth)
            readonly property real strength: Math.max(0, Math.min(1, root.strength))
            readonly property real glint: root.glint
            fragmentShader: Qt.resolvedUrl("shaders/droplet-bevel.frag.qsb")
        }

        ShapePath {
            fillColor: Qt.rgba(1, 1, 1, 1)   // mask only: the shader reads alpha
            strokeColor: "transparent"
            PathSvg { path: root.path }
        }
    }
}
