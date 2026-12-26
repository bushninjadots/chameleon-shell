import QtQuick
import qs.services
import qs.components

// ActivityVisual — the music visualiser of the activity pop-up (layout.activityPill.visualiser): a motion tracker, bars,
// dots or waves in the wallpaper's colours. It listens and moves only while it is seen and something plays.
Item {
    id: root
    property string look: ActivityService.visualiser
    property string output: ""
    property bool wanted: visible
    Accessible.ignored: true

    MusicBands { id: heard; wanted: root.wanted && root.look !== "off"; output: root.output }
    property real phase: 0
    FrameAnimation { running: root.visible && root.look === "wave" && heard.amount > 0.01; onTriggered: root.phase = (root.phase + Math.min(0.1, frameTime)) % 628.3185 }

    Loader { anchors.fill: parent; active: root.look === "tracker"; sourceComponent: ActivityTracker { music: heard } }
    ShaderEffect {
        anchors.fill: parent
        visible: root.look !== "off" && root.look !== "tracker" && root.width > 8 && root.height > 4
        blending: true
        fragmentShader: Qt.resolvedUrl("../../components/shaders/notch-visual.frag.qsb")

        function rgba(c) { return Qt.vector4d(c.r, c.g, c.b, 1) }
        function slot(base) { const b = visible ? heard.bands : null; return b ? Qt.vector4d(b[base] || 0, b[base + 1] || 0, b[base + 2] || 0, b[base + 3] || 0) : Qt.vector4d(0, 0, 0, 0) }
        property vector2d resolution: Qt.vector2d(width, height)
        property vector4d mood: Qt.vector4d(heard.amount, root.look === "dots" ? 1 : root.look === "wave" ? 2 : 0, root.phase, 0)
        property vector4d inkA: rgba(Theme.prismPrimary)
        property vector4d inkB: rgba(Theme.prismSecondary)
        property vector4d inkC: rgba(Theme.prismTertiary)
        property vector4d bandsA: slot(0)
        property vector4d bandsB: slot(4)
        property vector4d bandsC: slot(8)
    }
}
