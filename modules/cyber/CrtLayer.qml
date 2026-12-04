import QtQuick
import qs.services

// CrtLayer — the sandbox's .fx-crt as a plain Item: static scanlines (1 px dark every 3 px) + an elliptic vignette +
// a faint accent glow at the rim, drawn in one fragment pass (shaders/crt.frag). The shader has no time input, so the
// scene graph renders it once and the layer costs nothing while the screen is still.
// Motion (only with !Theme.reducedMotion and while live): the sandbox's crtFlicker blip every ~5 s (two frames of lower
// opacity) and, when `roll` is on, the slow bright band (off by default: it would redraw the whole screen every frame).
Item {
    id: crt
    property real intensity: 0.55             // 0..1 (sandbox material.crt)
    property bool active: true
    property bool roll: false
    readonly property bool motion: visible && active && !Theme.reducedMotion && intensity > 0
    property real flicker: 1

    ShaderEffect {
        anchors.fill: parent
        visible: crt.intensity > 0
        opacity: crt.intensity * crt.flicker
        property color glow: Theme.signal
        property real period: 3
        property size px: Qt.size(width, height)
        fragmentShader: Qt.resolvedUrl("shaders/crt.frag.qsb")
    }

    Rectangle {   // roll band (sandbox .fx-crt .roll), opt-in
        id: band
        visible: crt.roll && crt.motion
        width: crt.width; height: crt.height * 0.18
        y: -height
        opacity: crt.intensity
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.5; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.05) }
            GradientStop { position: 1; color: "transparent" }
        }
        NumberAnimation on y {
            running: band.visible
            from: -crt.height * 0.2; to: crt.height * 1.1
            duration: Theme.animMs(9000); loops: Animation.Infinite
        }
    }

    SequentialAnimation {   // crtFlicker: 97 % .75, 98 % 1, 99 % .85
        id: blip
        PropertyAction { target: crt; property: "flicker"; value: 0.75 }
        PauseAnimation { duration: Theme.animMs(50) }
        PropertyAction { target: crt; property: "flicker"; value: 1 }
        PauseAnimation { duration: Theme.animMs(50) }
        PropertyAction { target: crt; property: "flicker"; value: 0.85 }
        PauseAnimation { duration: Theme.animMs(50) }
        PropertyAction { target: crt; property: "flicker"; value: 1 }
    }
    Timer { interval: 5000; repeat: true; running: crt.motion; onTriggered: blip.restart() }
    onMotionChanged: if (!motion) { blip.stop(); flicker = 1 }
}
