import QtQuick
import qs.services

// LyricsInk — one line of the song turns into the next: the old words rise apart while the new ones gather from below, both
// as grains (LyricsCloud). The last picture is the new words themselves, so the real text can take over unseen.
Item {
    id: ink
    required property var host
    property bool centred: false
    property real leading: 1
    property bool busy: false
    property real k: 0                           // seconds since the change
    property real time: 0
    readonly property real pace: Math.max(0.5, Math.min(1.2, Theme.motionSpeed || 1))
    readonly property real whole: 0.72 * pace
    readonly property bool shown: visible
    onShownChanged: if (!shown) stop()

    function send(was, next) { old.words = was; fresh.words = next; k = 0; time = Math.random() * 40; busy = true }
    function stop() { busy = false }
    FrameAnimation {
        running: ink.busy
        onTriggered: {
            const dt = Math.min(0.05, frameTime)
            ink.time += dt
            ink.k += dt
            if (ink.k >= ink.whole) ink.stop()
        }
    }
    LyricsCloud { id: old; anchors.fill: parent; ink: ink; q: Math.min(1, ink.k / (0.5 * ink.pace)); drift: -1 }
    LyricsCloud { id: fresh; anchors.fill: parent; ink: ink; q: 1 - Math.max(0, Math.min(1, (ink.k - 0.1 * ink.pace) / (0.58 * ink.pace))); drift: 1 }
}
