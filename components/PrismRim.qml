import QtQuick
import QtQuick.Shapes
import qs.services

// PrismRim — 1–1.5px prismatic chrome rim (design/master-spec.md §2.2 + echo / press glint).
Item {
    id: root

    property string path: ""
    // the panel this rim runs round, when it swells with the screen frame (same values as its PopoutOutline)
    property var swell: null
    property rect swellBox
    layer.enabled: Boolean(swell && swell.source && swell.source.presence > 0.002 && drawing)
    layer.smooth: true
    layer.effect: PanelSwell { swell: root.swell; panelBox: root.swellBox; lit: false }
    property real rimWidth: 1.25
    property point windowOrigin: Qt.point(0, 0)
    property bool active: visible
    property bool trackPointer: true
    property real intensity: 0.9
    property real baseLevel: 0.28
    property real echo: 0.35
    property real pressGlint: 0
    property real glint: 0          // an outside one-shot sweep (GlintPulse.value): panel open, section switch
    // 1 while the surface is moving (opening, a section sliding): the rim softens (a little wider, dimmer), the
    // spec's "fluid state"; it eases back over 180 ms once the surface settles
    property real phase: 0
    property real _soft: Theme.reducedMotion ? 0 : phase
    Behavior on _soft { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
    property color colorA: Theme.prismPrimary
    property color colorB: Theme.prismTertiary
    property color colorC: Theme.prismSecondary

    function _origin() {
        const p = root.mapToItem(null, 0, 0)
        return Qt.point(root.windowOrigin.x + p.x, root.windowOrigin.y + p.y)
    }
    function triggerPress() {
        if (!root.drawing || Theme.reducedMotion) { pressAnim.stop(); pressGlint = 0; return }
        pressAnim.restart()
    }

    readonly property bool drawing: active && visible && !!Window.window && Window.window.visible && path !== "" && width > 0 && height > 0
    property bool _held: false

    Accessible.ignored: true

    function _hold(on) {
        if (on && !_held) { Light.users++; _held = true }
        else if (!on && _held) { Light.users = Math.max(0, Light.users - 1); _held = false }
    }
    onDrawingChanged: _hold(drawing)
    Component.onCompleted: _hold(drawing)
    Component.onDestruction: _hold(false)

    NumberAnimation {
        id: pressAnim
        target: root
        property: "pressGlint"
        from: 0; to: 1
        duration: Theme.animMs(260)   // master-spec §2.4: 220–300 ms
        easing.type: Easing.OutCubic
        onFinished: root.pressGlint = 0
    }

    // watches from the window's root item: a HoverHandler on this rim, stacked over a whole panel, starved every
    // HoverHandler under it on Qt 6.12 (Bento's pointer ink and Arrival orb never saw the cursor)
    HoverHandler {
        id: hover
        parent: root.Window.window ? root.Window.window.contentItem : root
        enabled: root.drawing && root.trackPointer
        onPointChanged: if (hover.hovered) {
            Light.pointerAt(root.windowOrigin.x + hover.point.scenePosition.x, root.windowOrigin.y + hover.point.scenePosition.y)
        }
        onHoveredChanged: if (!hover.hovered) Light.pointerLeft()
    }
    PointHandler {
        enabled: root.drawing
        target: root.parent
        acceptedButtons: Qt.AllButtons
        onActiveChanged: if (active) root.triggerPress()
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
                const deps = [root.x, root.y, root.width, root.height, root.windowOrigin]
                const o = deps && root._origin()
                return Qt.vector2d(Light.lightPos.x - o.x, Light.lightPos.y - o.y)
            }
            readonly property color colorA: Qt.rgba(root.colorA.r, root.colorA.g, root.colorA.b, 1)
            readonly property color colorB: Qt.rgba(root.colorB.r, root.colorB.g, root.colorB.b, 1)
            readonly property color colorC: Qt.rgba(root.colorC.r, root.colorC.g, root.colorC.b, 1)
            readonly property real intensity: Math.max(0, Math.min(1, root.intensity * (1 - 0.3 * root._soft)))
            readonly property real baseLevel: Math.max(0, Math.min(1, root.baseLevel))
            readonly property real echo: Math.max(0, Math.min(1, root.echo))
            readonly property real pressGlint: Math.max(root.pressGlint, root.glint)
            fragmentShader: Qt.resolvedUrl("shaders/prism-rim.frag.qsb")
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(1, 1, 1, 1)
            strokeWidth: root.rimWidth * (1 + 0.6 * root._soft)
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: root.path }
        }
    }
}
