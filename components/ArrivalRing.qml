pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// Shared GPU surface. Local gestures affect this instance only; desktop
// signals and their envelopes are sampled once by ArrivalCore.
ShaderEffect {
    id: ring
    required property real sourceTime
    required property vector2d ringCenter
    required property real ringRadius
    property bool wheelPreview: false
    property bool coveredCenter: false
    property bool listening: true
    property bool compact: ringRadius < 20
    property real press: 0                 // an owner's own press spring, 0..1: the ring draws in with it
    property bool pressable: true          // false: no press squeeze, so a control under the ring gets its clicks
    property int fixedGlyph: -1
    property bool noResults: false
    readonly property bool live: listening && visible && opacity > 0 && width > 0 && height > 0
        && !!Window.window && Window.window.visible && GraphicsInfo.api !== GraphicsInfo.Software
    readonly property bool moving: live && ArrivalCore.motion
    UsersDemand { service: ArrivalCore; active: ring.live }

    fragmentShader: Qt.resolvedUrl("shaders/arrival-core.frag.qsb")
    readonly property real time: sourceTime + (moving ? ArrivalCore.daylight * ArrivalCore.intensity : 0)
    property int preview: -1
    readonly property int choice: fixedGlyph >= 0 ? fixedGlyph : preview >= 0 ? preview
        : noResults && ArrivalCore.desktop && !ArrivalCore.quiet ? ContextProfile.inkGlyphs.indexOf("fracture")
        : ArrivalCore.index
    property real glyphMode: 0
    property real previous: 0
    property real blend: 1
    property real squeeze: 0
    property real burst: 0
    readonly property vector4d evolution: Qt.vector4d(previous, blend, moving ? Math.max(squeeze, Math.min(1, press)) : 0, burst)
    readonly property vector4d echoData: live ? Qt.vector4d(compact ? 0 : ArrivalCore.memory, ArrivalCore.bass,
        ArrivalCore.transfer ? ArrivalCore.transfer.progress : -1, ArrivalCore.intensity) : Qt.vector4d(0, 0, -1, 0)
    readonly property vector4d strands: live ? Qt.vector4d(
        compact ? (ArrivalCore.team.waiting ? -1 : 0) : ArrivalCore.team.count, compact ? 0 : ArrivalCore.team.bits,
        ArrivalCore.phase, ArrivalCore.satellite) : Qt.vector4d(0, 0, 0, 0)
    readonly property real rimBias: coveredCenter ? 1 : 0
    // least halo opacity behind the ring (shader uniform): 0 draws nothing outside the ink, for frameless desktop widgets
    property real haloFloor: 0.16
    // 1: bgTex is a picture of what lies behind, and the ink is made from it (shader uniform)
    property real soak: 0

    // throw a ring of drops outward once (a press does this by itself)
    function splash() { if (moving) shock.restart() }
    function settle() {
        morph.stop()
        glyphMode = choice
        previous = choice
        blend = 1
    }
    onChoiceChanged: transition()
    function transition() {
        if (!moving) { settle(); return }
        if (glyphMode === choice) return
        // Reverse from the same mixture. For a third shape, consume the
        // latest request at the endpoint without snapping to either shape.
        if (morph.running && choice !== previous) return
        const start = morph.running ? 1 - blend : 0
        morph.stop()
        previous = glyphMode
        glyphMode = choice
        blend = start
        morph.from = start
        morph.duration = Theme.animMs(640 * (1 - start))
        morph.start()
    }
    Component.onCompleted: settle()
    onMovingChanged: if (!moving) {
        previewTimer.stop(); preview = -1
        collapse.stop(); shock.stop()
        squeeze = 0; burst = 0
        settle()
    }
    NumberAnimation { id: morph; target: ring; property: "blend"; to: 1; easing.type: Easing.InOutCubic; onFinished: Qt.callLater(ring.transition) }
    NumberAnimation { id: collapse; target: ring; property: "squeeze"; duration: Theme.animMs(300); easing.type: Easing.OutCubic }
    NumberAnimation { id: shock; target: ring; property: "burst"; from: 0; to: 1; duration: Theme.animMs(550); easing.type: Easing.OutQuad }
    Timer { id: previewTimer; interval: 3800; onTriggered: ring.preview = -1 }

    Item {
        x: ring.ringCenter.x - width / 2
        y: ring.ringCenter.y - height / 2
        width: ring.ringRadius * 2.4
        height: width
        // Passive grab: scrub, transport, selection and drag handlers retain ownership.
        TapHandler {
            enabled: ring.moving && ring.pressable
            gesturePolicy: TapHandler.DragThreshold
            onPressedChanged: {
                if (!ring.moving) return
                collapse.stop()
                collapse.to = pressed ? ArrivalCore.intensity : 0
                collapse.restart()
                if (!pressed) shock.restart()
            }
            onCanceled: shock.stop()
        }
        WheelHandler {
            enabled: ring.wheelPreview && ring.moving
            onWheel: event => {
                const n = ContextProfile.inkGlyphs.length
                ring.preview = (ring.choice + (event.angleDelta.y > 0 ? 1 : -1) + n) % n
                previewTimer.restart()
            }
        }
    }
}
