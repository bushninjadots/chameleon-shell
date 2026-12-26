import QtQuick
import qs.services

// GamesInk — another game comes first: its cover flows into the large place while the old one flows onto the shelf
// (GamesFlow). It begins and ends as the pictures themselves, so the tiles leave and take over unseen.
Item {
    id: ink
    required property var host
    property bool busy: false
    property real q: 0
    property real time: 0
    readonly property real whole: 0.85 * Math.max(0.5, Math.min(1.2, Theme.motionSpeed || 1))
    property real waited: 0
    readonly property bool shown: visible
    onShownChanged: if (!shown) stop()

    // was / next: { id, from: rect | null, into: rect | null }
    function send(was, next) { old.trip = was; fresh.trip = next; q = 0; waited = 0; time = Math.random() * 40; busy = true }
    function stop() { busy = false; old.trip = null; fresh.trip = null }
    FrameAnimation {
        running: ink.busy
        onTriggered: {
            const dt = Math.min(0.05, frameTime)
            ink.time += dt
            if ((old.loading || fresh.loading) && ink.waited < 0.5) { ink.waited += dt; return }      // a picture is still being read
            ink.q = Math.min(1, ink.q + dt / ink.whole)
            if (ink.q >= 1) ink.stop()
        }
    }
    GamesFlow { id: old; anchors.fill: parent; ink: ink; leaves: true }
    GamesFlow { id: fresh; anchors.fill: parent; ink: ink; leaves: false }
}
