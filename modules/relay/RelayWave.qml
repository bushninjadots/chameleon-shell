import QtQuick
import QtQuick.Shapes
import qs.services
import "RelayGeom.js" as RG

// RelayWave — the live waveform in the console dip: two sines under a half-sine envelope, the first driven by the
// kick (low bins of AudioService.spectrum, cava), the second by the mids. Steps on a FrameAnimation only while a
// sound is playing (MPRIS or a PipeWire stream, host.audioPlaying), the bar is on screen and motion is allowed; otherwise two flat idle lines.
// rail: the vertical console's RG.vframe; when set, the waveform is transposed into its dip.
Item {
    id: root

    required property var host
    property var rail: null
    readonly property var g: host.g
    function mk(t, amp, freq, speed) { return rail ? RG.vwave(rail, t, amp, freq, speed) : RG.wave(g, t, amp, freq, speed) }
    readonly property bool running: host.motion && host.audioPlaying
    property real t: 0
    property var w1: mk(0, 0.4, 14, -9)
    property var w2: mk(0, 0.3, 22, 6)

    function idle() { w1 = mk(0, 0.4, 14, -9); w2 = mk(0, 0.3, 22, 6) }
    onGChanged: if (!running) idle()
    onRailChanged: if (!running) idle()
    onRunningChanged: if (!running) idle()

    function bin(i) { const s = AudioService.spectrum; return s && s.length > i ? Number(s[i]) || 0 : 0 }

    FrameAnimation {
        running: root.running
        onTriggered: {
            root.t += frameTime
            const kick = (root.bin(0) + root.bin(1) + root.bin(2)) / 3
            const mid = (root.bin(7) + root.bin(9) + root.bin(12)) / 3
            root.w1 = root.mk(root.t, 2 + kick * 10, 14, -9)
            root.w2 = root.mk(root.t, 1 + mid * 7, 22, 6)
        }
    }

    Shape {
        anchors.fill: parent
        opacity: root.host.bootIn(900, 500)
        // default (geometry) renderer: these polylines change every frame, which is the CurveRenderer's most expensive case
        ShapePath {                               // mid line, second accent
            strokeColor: root.host.a(root.host.on2Ink, 0.7)
            strokeWidth: 1.4
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathPolyline { path: root.w2 }
        }
        ShapePath {                               // kick line glow
            strokeColor: root.host.a(root.host.onInk, 0.22)
            strokeWidth: 4
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathPolyline { path: root.w1 }
        }
        ShapePath {                               // kick line
            strokeColor: root.host.onInk
            strokeWidth: 1.4
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathPolyline { path: root.w1 }
        }
    }
}
