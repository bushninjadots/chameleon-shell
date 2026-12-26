import QtQuick
import qs.services

// ActivityTracker — ActivityVisual's motion tracker. A sweep leaves on every beat (or by itself after a while) and takes the
// loudness of the twelve bands with it; the contacts stay where that sweep found them until the next one passes.
ShaderEffect {
    id: root
    required property var music          // MusicBands
    readonly property real travel: 0.62  // seconds from the foot of the fan to its rim
    property real since: 9
    property real gap: 9
    property var found: []
    property var before: []
    property real usual: 0               // the bass as it has been lately; a beat stands out from it

    FrameAnimation {
        running: root.visible && root.music.amount > 0.01
        onTriggered: {
            const dt = Math.min(0.1, frameTime), b = root.music.bands || [], bass = Math.max(b[0] || 0, b[1] || 0)
            root.since += dt
            const beat = bass > 0.12 && bass > root.usual * 1.18 + 0.03
            root.usual += (bass - root.usual) * Math.min(1, dt * 5)
            if (root.since < 0.5 || (!beat && root.since < 1.5)) return
            root.before = root.found; root.gap = root.since
            root.found = b.slice(); root.since = 0
        }
    }

    blending: true
    fragmentShader: Qt.resolvedUrl("../../components/shaders/notch-tracker.frag.qsb")
    function slot(list, base) { return Qt.vector4d(list[base] || 0, list[base + 1] || 0, list[base + 2] || 0, list[base + 3] || 0) }
    property vector2d resolution: Qt.vector2d(width, height)
    property vector4d sweep: Qt.vector4d(since, gap, travel, music.amount)
    property vector4d ink: Qt.vector4d(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 1)
    property vector4d hot: Qt.vector4d((Theme.prismPrimary.r + 2 * Theme.text.r) / 3, (Theme.prismPrimary.g + 2 * Theme.text.g) / 3, (Theme.prismPrimary.b + 2 * Theme.text.b) / 3, 1)
    property vector4d nowA: slot(found, 0)
    property vector4d nowB: slot(found, 4)
    property vector4d nowC: slot(found, 8)
    property vector4d lastA: slot(before, 0)
    property vector4d lastB: slot(before, 4)
    property vector4d lastC: slot(before, 8)
}
