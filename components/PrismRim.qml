import QtQuick
import QtQuick.Shapes
import qs.services

// PrismRim — 1–1.5px prismatic chrome rim (design/master-spec.md §2.2).
// Strokes `path` (an SVG path in this item's coords, e.g. AdaptiveContainer.pathFor(rimWidth / 2)) into a mask
// layer, and shaders/prism-rim.frag colours it: OKLab blend primary → tertiary → secondary, brightest where the
// edge faces Light.lightPos. The rim follows the container's exact geometry (radius, chamfer, notches, skew).
// Uniforms only change with the light or theme, so a resting rim adds no frames. Holds Light.users while active.
// `windowOrigin` is the host window's top-left in global logical px (screen.x/y + layer-shell offset); the rim adds
// its own position in the window. Hovering the rim's item feeds the pointer to Light (direct, no glide).
Item {
    id: root

    property string path: ""
    property real rimWidth: 1.25
    property point windowOrigin: Qt.point(0, 0)
    property bool active: visible
    property real intensity: 0.9
    property real baseLevel: 0.28
    property color colorA: Theme.prismPrimary
    property color colorB: Theme.prismTertiary
    property color colorC: Theme.prismSecondary

    // global top-left of this item; re-evaluated with the light and with this item's own geometry
    function _origin() {
        const p = root.mapToItem(null, 0, 0)
        return Qt.point(root.windowOrigin.x + p.x, root.windowOrigin.y + p.y)
    }

    readonly property bool drawing: active && path !== "" && width > 0 && height > 0
    property bool _held: false

    Accessible.ignored: true

    function _hold(on) {
        if (on && !_held) { Light.users++; _held = true }
        else if (!on && _held) { Light.users = Math.max(0, Light.users - 1); _held = false }
    }
    onDrawingChanged: _hold(drawing)
    Component.onCompleted: _hold(drawing)
    Component.onDestruction: _hold(false)

    HoverHandler {
        id: hover
        enabled: root.drawing
        onPointChanged: if (hover.hovered) {
            const o = root._origin()
            Light.pointerAt(o.x + hover.point.position.x, o.y + hover.point.position.y)
        }
        onHoveredChanged: if (!hover.hovered) Light.pointerLeft()
    }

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
            readonly property color colorA: Qt.rgba(root.colorA.r, root.colorA.g, root.colorA.b, 1)
            readonly property color colorB: Qt.rgba(root.colorB.r, root.colorB.g, root.colorB.b, 1)
            readonly property color colorC: Qt.rgba(root.colorC.r, root.colorC.g, root.colorC.b, 1)
            readonly property real intensity: Math.max(0, Math.min(1, root.intensity))
            readonly property real baseLevel: Math.max(0, Math.min(1, root.baseLevel))
            fragmentShader: Qt.resolvedUrl("shaders/prism-rim.frag.qsb")
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(1, 1, 1, 1)   // mask only: the shader reads alpha
            strokeWidth: root.rimWidth
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: root.path }
        }
    }
}
