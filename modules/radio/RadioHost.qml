pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// RadioHost — the creature at the microphone (hosts/<id>.png), drawn in the theme's ink by shaders/radio-host.frag. On a clear station
// only the mouth moves; another host crumbles into ash and gathers as the next one, and off a station there is only static. At rest nothing runs.
Item {
    id: host
    property url sheet: ""               // three pictures under each other: mouth shut, half open, open
    property real level: 0               // how loud the host is right now, 0..1
    property real loose: 0               // 0 a clear station .. 1 only static
    property color ink: Theme.text
    property color glow: Theme.prismPrimary
    property int front: 0                // which picture holds the host you see
    property real turn: 1
    property real time: 0
    property real drift: loose
    property real mouth: Math.min(2, level * 2.6)
    Behavior on drift { NumberAnimation { duration: Theme.animMs(320); easing.type: Easing.OutCubic } }
    Behavior on mouth { NumberAnimation { duration: Theme.animMs(80) } }

    onSheetChanged: {
        const idle = front === 0 ? b : a
        // the host from before is still in the other picture: nothing to load, so nothing would call show()
        if (idle.source == sheet) show(1 - front)
        else idle.source = sheet
    }
    Component.onCompleted: a.source = sheet
    function show(which) {
        const page = which === 0 ? a : b
        if (which === front || page.source != sheet || page.status !== Image.Ready) return
        front = which
        swing.restart()
    }
    NumberAnimation { id: swing; target: host; property: "turn"; from: 0; to: 1; duration: Theme.animMs(900); easing.type: Easing.InOutSine }
    FrameAnimation { running: host.visible && (host.drift > 0.01 || swing.running); onTriggered: host.time = (host.time + Math.min(0.1, frameTime)) % 600 }

    Image { id: a; visible: false; asynchronous: true; onStatusChanged: host.show(0) }
    Image { id: b; visible: false; asynchronous: true; onStatusChanged: host.show(1) }
    ShaderEffect {
        anchors.fill: parent
        blending: true
        Accessible.ignored: true
        readonly property real mouth: host.mouth
        readonly property real turn: host.turn
        readonly property real loose: host.drift
        readonly property real time: host.time
        readonly property real grain: 1.5
        readonly property vector2d size: Qt.vector2d(host.width, host.height)
        readonly property color ink: host.ink
        readonly property color glow: host.glow
        readonly property var was: host.front === 0 ? b : a
        readonly property var now: host.front === 0 ? a : b
        fragmentShader: Qt.resolvedUrl("../../components/shaders/radio-host.frag.qsb")
    }
}
