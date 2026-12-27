import QtQuick
import qs.services

// InkClock — when an ink backdrop draws its next picture. `fast` (the pointer, a glide): every frame of the screen.
// Otherwise with the music's own levels, 30 a second, so the ink and the bars that follow the music share their
// pictures instead of drawing the panel once each; and 15 a second when no levels come.
Item {
    id: root
    property bool live: false
    property bool fast: true
    property real _last: 0
    signal tick(real dt)

    visible: false
    function _step() {
        const now = Date.now(), dt = Math.max(0, Math.min(0.1, (now - root._last) / 1000))
        root._last = now
        slow.restart()
        root.tick(dt)
    }
    FrameAnimation {
        running: root.live && root.fast
        onTriggered: { root._last = Date.now(); root.tick(Math.min(0.1, frameTime)) }
    }
    Connections {
        target: AudioService
        enabled: root.live && !root.fast
        function onSpectrumChanged() { root._step() }
    }
    Timer { id: slow; interval: 67; repeat: true; running: root.live && !root.fast; onTriggered: root._step() }
}
