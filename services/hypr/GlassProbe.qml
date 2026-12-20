import QtQuick
import Quickshell.Io

// Hyprland changefloatingmode is event driven, but dragging within a
// workspace emits no move event. Query only the focused floating client.
Process {
    id: probe
    required property var client
    required property bool active
    readonly property bool watching: active && Boolean(client?.floating && client.address && !client.fullscreen)
    property var position: null
    property int burst: 0
    readonly property bool moving: burst > 0
    command: ["hyprctl", "-j", "activewindow"]
    onClientChanged: { position = null; burst = 0 }
    onWatchingChanged: if (!watching) { position = null; burst = 0 }
    property Timer sampler: Timer {
        running: probe.watching
        interval: probe.moving ? 80 : 650
        repeat: true
        onTriggered: if (!probe.running) probe.running = true
    }
    function accept(text) {
        if (!probe.watching || !text) return
        let w
        try { w = JSON.parse(text) } catch (_) { return }
        if (!w || w.address !== probe.client.address || !w.at || !w.size) return
        const x = w.at[0] + w.size[0] / 2, y = w.at[1] + w.size[1] / 2
        if (!isFinite(x) || !isFinite(y)) return
        if (probe.position && x === probe.position.x && y === probe.position.y) {
            if (probe.burst) probe.burst--
            return
        }
        probe.burst = 4
        probe.position = Qt.point(x, y)
    }
    stdout: StdioCollector { onStreamFinished: probe.accept(text) }
}
