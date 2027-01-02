pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components

// BentoInkBackdrop — living Inkform GPU layer behind BentoSlab: vibrant Matugen SilkField ribbons,
// pointer-reactive InkOrb C-ring pulling wallpaper pigment, pulse wave, edge hairlines & '+' marks.
// Intentionally does not claim AudioService.spectrumUsers so idle/offscreen audio accounting stays zero.
Item {
    id: root
    required property bool shown
    property real cornerRadius: Theme.corner(8)
    property real cut: 0           // the panel's lower corners are cut off by so much (a cut look's island): nothing is drawn out there
    property bool edgeMarks: true
    property bool lineless: ShellState.lineless      // a widget has a switch of its own
    property string openEdge: ""   // "top" | "bottom": that edge opens into the bar, so it draws no hairline (it read as a seam)
    property bool showAmbientOrb: true
    property real scrim: 0.86      // how much of the ink it covers; less on glass, so the panel keeps the tone of the bar it grows out of
    property bool scrimAll: false   // cover the ink with the readable Theme.base scrim (dense card views)
    property real silkOpacity: 0.56
    property bool useExternalPointer: false
    property vector2d extMousePos: Qt.vector2d(-999, -999)
    property real extMouseStrength: 0
    // The silk moves while the pointer does, slows down over a moment and holds its last frame, so an open panel costs
    // nothing at rest (DESIGN.md: no idle animation). Every panel but a control center with music playing (BentoSlab).
    property bool settleWhenIdle: true
    readonly property bool awake: !root.settleWhenIdle || root._left > 0
    property real _left: 0          // seconds until it rests
    property real _pace: 1          // 0..1: how fast the ink goes, so it neither stops nor starts with a jerk
    readonly property string inkLook: (ShellState.layout || {}).inkBackdrop || "ribbons"
    readonly property bool livelyMode: ((ShellState.layout || {}).pointerInk || "subtle") === "lively"
    readonly property alias time: silk.time
    readonly property alias wallTex: wallTex

    property real pulseVal: 0

    function wake() { root._left = root.shown ? 2.2 : 0 }
    onSettleWhenIdleChanged: root.wake()
    onActivePointerPosChanged: root.wake()

    function kick(dir) {
        if (!silk.visible) return
        root.wake()
        silk.kick(dir || 1)
        pulseAnim.restart()
    }

    function wallColor(key, fallbackKey) {
        const m0 = Theme.matugenData || ({}), m = Theme.isLight && m0.light ? m0.light : m0   // light mode: the palette's light block
        let v = m[key] || (m.colors && m.colors[key])
        if (!v && fallbackKey) v = m[fallbackKey] || (m.colors && m.colors[fallbackKey])
        return v ? Qt.color(String(v)) : null
    }

    SequentialAnimation {
        id: pulseAnim
        NumberAnimation { target: root; property: "pulseVal"; from: 0; to: 0.88; duration: Theme.animMs(130); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "pulseVal"; to: 0; duration: Theme.animMs(520); easing.type: Easing.OutQuad }
    }

    WallpaperTex {
        id: wallTex
        wallpaperPath: silk.visible ? WallpaperService.current : ""
    }

    HoverHandler {
        id: hover
        enabled: !root.useExternalPointer && root.shown && !Theme.reducedMotion
        blocking: false
    }

    property real _intMouseStrength: 0
    property vector2d _vel: Qt.vector2d(0, 0)
    property vector2d _lastPtr: Qt.vector2d(-999, -999)
    onShownChanged: if (!shown) { _vel = Qt.vector2d(0, 0); _lastPtr = Qt.vector2d(-999, -999); _left = 0 } else { _pace = 1; wake() }
    Component.onCompleted: root.wake()
    readonly property vector2d activePointerPos: root.useExternalPointer ? root.extMousePos : Qt.vector2d(hover.point.position.x, hover.point.position.y)
    readonly property real activePointerStrength: Math.min(1, (root.useExternalPointer ? root.extMouseStrength : root._intMouseStrength) * (root.livelyMode ? 1.25 : 1.0))

    SilkField {
        id: silk
        anchors { fill: parent; bottomMargin: root.cut }
        visible: root.shown && !Theme.reducedMotion && root.inkLook !== "off" && width > 0 && height > 0
        opacity: root.silkOpacity
        chroma: 1.0
        pulse: root.pulseVal
        avoidHue: -1
        wallpaperTint: false
        mouseStrength: root.activePointerStrength
        colors: root.wallColor("prismPrimary") ? ({
            crest: root.wallColor("prismPrimary"),
            body: root.wallColor("prismSecondary", "prismPrimary"),
            glow: root.wallColor("prismTertiary", "prismPrimary"),
            base: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.04)
        }) : ({
            crest: Theme.prismPrimary,
            body: Theme.prismSecondary,
            glow: Theme.prismTertiary,
            base: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.04)
        })
        mousePos: root.activePointerPos
    }

    // Signature Inkform ambient GPU C-ring glowing cleanly across the Bento mosaic
    ArrivalRing {
        id: ambientOrb
        visible: root.shown && !Theme.reducedMotion && root.showAmbientOrb && width > 0 && height > 0
        x: Math.round(root.width * 0.36 - width / 2)
        y: Math.round(root.height * 0.54 - height / 2)
        width: 340
        height: 340
        opacity: Math.min(0.85, 0.42 + root.pulseVal * 0.38)
        Accessible.ignored: true

        readonly property vector2d res: Qt.vector2d(width, height)
        ringCenter: Qt.vector2d(width * 0.5, height * 0.5)
        ringRadius: 108.0 + root.pulseVal * 8.0
        sourceTime: silk.time
        readonly property real ringAlpha: 0.92
        readonly property real mouseStrength: root.activePointerStrength
        readonly property vector2d mousePos: Qt.vector2d(root.activePointerPos.x - x, root.activePointerPos.y - y)
        readonly property vector2d mouseVel: root._vel
        readonly property vector4d baseColor: Qt.vector4d(Theme.base.r, Theme.base.g, Theme.base.b, 0.08)   // not a color: see SilkField.qml
        readonly property color inkColor: Theme.text
        readonly property color primaryColor: Theme.prismPrimary
        readonly property color secondaryColor: Theme.prismSecondary
        readonly property color tertiaryColor: Theme.prismTertiary
        readonly property real hasBgTex: wallTex.ready ? 1.0 : 0.0
        readonly property var bgTex: wallTex
    }

    // with music and nothing else to follow, the ink keeps the music's own pace (InkClock)
    InkClock {
        live: (silk.visible || ambientOrb.visible) && root.awake
        fast: root._left > 0 || !MprisService.playing
        onTick: dt => {
            const k = Math.min(3, dt * 60)
            root._left = Math.max(0, root._left - dt)
            const want = root.settleWhenIdle ? Math.min(1, root._left / 0.9) : 1
            root._pace += (want - root._pace) * Math.min(1, dt * 8)
            silk.time += dt * root._pace
            const mp = root.activePointerPos
            if (mp.x > -500 && root._lastPtr.x > -500 && root.activePointerStrength > 0.01) {
                const vx = Math.max(-28, Math.min(28, (mp.x - root._lastPtr.x) / Math.max(0.25, k)))
                const vy = Math.max(-28, Math.min(28, (mp.y - root._lastPtr.y) / Math.max(0.25, k)))
                root._vel = Qt.vector2d(root._vel.x * 0.72 + vx * 0.28, root._vel.y * 0.72 + vy * 0.28)
            } else { root._vel = Qt.vector2d(root._vel.x * 0.85, root._vel.y * 0.85) }
            root._lastPtr = mp
            if (!root.useExternalPointer)
                root._intMouseStrength += ((hover.hovered ? 1 : 0) - root._intMouseStrength) * (1 - Math.pow(0.9, k))
        }
    }

    // Subtle Inkform fading edge hairlines & registration marks
    Rectangle {
        visible: root.scrimAll && root.cut <= 0
        anchors.fill: parent
        radius: root.cornerRadius
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, root.scrim)
        Accessible.ignored: true
    }

    Shape {
        visible: root.scrimAll && root.cut > 0
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, root.scrim); strokeWidth: -1
            PathSvg { path: `M0 0H${root.width}V${root.height - root.cut}L${root.width - root.cut} ${root.height}H${root.cut}L0 ${root.height - root.cut}Z` }
        }
    }

    Rectangle {
        visible: root.edgeMarks && !root.lineless && root.openEdge !== "top"
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8; topMargin: 2 }
        height: 1; opacity: 0.55
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: Theme.hairline }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Rectangle {
        visible: root.edgeMarks && !root.lineless && root.openEdge !== "bottom"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8; bottomMargin: 2 }
        height: 1; opacity: 0.55
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: Theme.hairline }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Text {
        visible: root.edgeMarks && !root.lineless && root.cut <= 0
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: 4; bottomMargin: 0 }
        text: "+"; color: Theme.muted; opacity: 0.55
        font { family: Theme.fontMono; pixelSize: Theme.sizeRead }
        Accessible.ignored: true
    }

    Text {
        visible: root.edgeMarks && !root.lineless && root.cut <= 0
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 4; bottomMargin: 0 }
        text: "+"; color: Theme.muted; opacity: 0.55
        font { family: Theme.fontMono; pixelSize: Theme.sizeRead }
        Accessible.ignored: true
    }
}
