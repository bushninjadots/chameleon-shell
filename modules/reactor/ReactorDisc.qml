import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import qs.services
import "ReactorGeom.js" as G

// ReactorDisc — the reactor's centre (sandbox drawDisc): the track art turning like a record inside a circle, darkened
// toward the middle, with a mirrored radial visualiser drawn into it from the live spectrum (AudioService, held only
// while shown and playing), faint grooves and an accent rim. Art: MultiEffect circle mask on a GPU-rotated Image;
// the bars: a Canvas repainted per spectrum frame (the audio-visualiser exemption in DESIGN.md).
Item {
    id: disc
    required property var host
    property real r: 60
    width: disc.r * 2
    height: disc.r * 2
    Accessible.ignored: true

    // ── spectrum stream refcount (as SpectrumVis) ──
    property bool holding: false
    readonly property bool shouldHold: disc.visible && disc.host.active && MprisService.playing
    function sync() {
        if (disc.shouldHold && !disc.holding) { AudioService.spectrumUsers++; disc.holding = true }
        else if (!disc.shouldHold && disc.holding) { AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1); disc.holding = false }
    }
    onShouldHoldChanged: disc.sync()
    Component.onCompleted: disc.sync()
    Component.onDestruction: if (disc.holding) AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1)

    Item {
        id: artSrc
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle { anchors.fill: parent; color: Theme.surface }
        Image {
            anchors.centerIn: parent
            width: parent.width * 1.15
            height: width
            source: MprisService.artUrl
            sourceSize: Qt.size(256, 256)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            rotation: disc.host.angle
        }
    }
    Rectangle { id: circle; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true; antialiasing: true }
    MultiEffect {
        anchors.fill: parent
        source: artSrc
        maskEnabled: true
        maskSource: circle
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }

    // darken toward the centre so the bars read
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: disc.r; centerY: disc.r; centerRadius: disc.r
                focalX: disc.r; focalY: disc.r; focalRadius: disc.r * 0.1
                GradientStop { position: 0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.75) }
                GradientStop { position: 0.6; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.25) }
                GradientStop { position: 1; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.55) }
            }
            PathAngleArc { centerX: disc.r; centerY: disc.r; radiusX: disc.r; radiusY: disc.r; startAngle: 0; sweepAngle: 360 }
        }
    }

    Canvas {
        id: bars
        anchors.fill: parent
        readonly property bool onScreen: disc.visible && disc.host.active
        readonly property var spec: MprisService.playing && bars.onScreen ? G.resample(AudioService.spectrum, 48) : []
        onSpecChanged: if (bars.onScreen) bars.requestPaint()
        onOnScreenChanged: if (bars.onScreen) bars.requestPaint()
        Connections {
            target: disc.host
            function onInkChanged() { bars.requestPaint() }
            function onInk2Changed() { bars.requestPaint() }
        }
        onPaint: {
            const g = getContext("2d")
            g.reset()
            const r = disc.r, n = 48, r0 = r * 0.34, tau = Math.PI * 2
            g.translate(r, r)
            g.globalCompositeOperation = "lighter"
            g.lineCap = "butt"
            g.lineWidth = Math.max(1.4, tau * r0 / (n * 2) * 0.55)
            const a1 = String(disc.host.ink), a2 = String(disc.host.ink2)
            for (let k = 0; k < n * 2; k++) {
                const v = bars.spec.length ? bars.spec[k < n ? k : n * 2 - 1 - k] : 0
                const a = (k / (n * 2)) * tau - Math.PI / 2, len = 3 + v * (r - r0 - 6)
                g.strokeStyle = k % 2 ? a1 : a2
                g.globalAlpha = 0.45 + v * 0.55
                g.beginPath()
                g.moveTo(Math.cos(a) * r0, Math.sin(a) * r0)
                g.lineTo(Math.cos(a) * (r0 + len), Math.sin(a) * (r0 + len))
                g.stroke()
            }
            g.globalCompositeOperation = "source-over"
            g.globalAlpha = 0.07
            g.strokeStyle = String(Theme.text)
            g.lineWidth = 1
            for (let k = 1; k < 5; k++) { g.beginPath(); g.arc(0, 0, r0 + (r - r0) * k / 5, 0, tau); g.stroke() }
        }
    }

    // rim
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: 1.2
        border.color: Qt.rgba(disc.host.ink.r, disc.host.ink.g, disc.host.ink.b, 0.8)
        antialiasing: true
    }
}
