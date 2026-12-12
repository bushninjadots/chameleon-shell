import QtQuick
import qs.services

// InkGrains — one Inkform effect (WindowInk, DropInk) drawn on the GPU: dust, the app icon's dots, the rim's grains and the bloom's
// splash, up to ~1940 quads in one draw (shaders/ink-grains.vert computes every position from the quad index and the
// clock; the Canvas original was retired in chameleon-owd1). The CPU only moves `now` each frame.
ShaderEffect {
    id: root
    required property var fx                 // InkFx.make(...), placeIcon() when it has an icon
    property real now: 0
    property real livingTime: 0
    property url iconUrl: ""
    property var iconBounds: null             // IconSampler.boxes[cls]
    property bool originalColors: false

    blending: true
    mesh: GridMesh { resolution: Qt.size(root.cols, 1) }
    vertexShader: Qt.resolvedUrl("../../components/shaders/ink-grains.vert.qsb")
    fragmentShader: Qt.resolvedUrl("../../components/shaders/ink-grains.frag.qsb")
    Accessible.ignored: true

    readonly property real cols: 2 * (360 + 256 + 1200 + 128) - 1  // DUST_MAX + ICON_N + GRAIN_MAX + SPLASH_N quads (ink-grains.vert)
    readonly property vector4d rect: Qt.vector4d(fx.rect.x, fx.rect.y, fx.rect.width, fx.rect.height)
    readonly property vector4d area: Qt.vector4d(fx.area.x, fx.area.y, fx.area.width, fx.area.height)
    readonly property vector2d orb: Qt.vector2d(fx.cx, fx.cy)
    readonly property real orbR: fx.orbR
    readonly property real ms: Math.max(0, root.now - fx.born)
    readonly property real dur: fx.dur
    readonly property real openFx: fx.open ? 1 : 0
    readonly property real time: root.livingTime
    readonly property real nHalf: fx.nHalf
    readonly property real step_: fx.step
    readonly property real nDust: Math.min(360, fx.nDust)
    readonly property real hasIcon: fx.hasIcon && iconImg.status === Image.Ready && root.iconBounds ? 1 : 0
    readonly property real original: root.originalColors ? 1 : 0
    readonly property vector4d iconBox: root.iconBounds ? Qt.vector4d(root.iconBounds[0], root.iconBounds[1], root.iconBounds[2], 0) : Qt.vector4d(16, 16, 32, 0)
    readonly property color primary: Theme.prismPrimary
    readonly property color secondary: Theme.prismSecondary
    readonly property color textCol: Theme.text
    readonly property var icon: iconImg

    Image {                                   // drawn 32×32 like IconSampler's canvas, so its box lines up
        id: iconImg
        visible: false
        width: 32; height: 32
        source: root.iconUrl
        sourceSize: Qt.size(32, 32)
        fillMode: Image.Stretch
        smooth: false
    }
}
