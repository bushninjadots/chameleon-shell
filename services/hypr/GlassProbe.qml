import QtQuick
import Quickshell.Hyprland

// Hyprland changefloatingmode is event driven, but dragging within a
// workspace emits no move event. Follow only the focused floating client,
// over Quickshell's own Hyprland socket (no program is started).
QtObject {
    id: probe
    required property var client
    required property bool active
    readonly property bool watching: active && Boolean(client?.floating && client.address && !client.fullscreen)
    property var position: null
    property int burst: 0
    readonly property bool moving: burst > 0
    onClientChanged: { position = null; burst = 0 }
    onWatchingChanged: if (!watching) { position = null; burst = 0 }
    property Timer sampler: Timer {
        running: probe.watching
        interval: probe.moving ? 80 : 650
        repeat: true
        onTriggered: {   // the answer to the previous request, then the next request
            probe.accept(Hyprland.toplevels.values.find(t => t.lastIpcObject?.address === probe.client.address)?.lastIpcObject)
            Hyprland.refreshToplevels()
        }
    }
    function accept(w) {
        if (!probe.watching || !w || w.address !== probe.client.address || !w.at || !w.size) return
        const x = w.at[0] + w.size[0] / 2, y = w.at[1] + w.size[1] / 2
        if (!isFinite(x) || !isFinite(y)) return
        if (probe.position && x === probe.position.x && y === probe.position.y) {
            if (probe.burst) probe.burst--
            return
        }
        probe.burst = 4
        probe.position = Qt.point(x, y)
    }
}
