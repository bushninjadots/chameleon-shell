pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs.services

// PrismReact — what the prism answers on its own (bars.<id>.prism.react): a new track or play, a workspace switch,
// volume, a new notification, plugging in or unplugging, low battery, the network dropping or joining, new updates.
// Each flips the prism's front over to show the first listed module one of its faces holds (PrismFlash), then back;
// the prism itself stays on its face. Events whose modules are on no face are ignored.
Item {
    id: react
    required property var prism
    readonly property bool on: prism.react
    visible: false

    property int lastNotes: 0
    property int lastUpdates: 0
    property real lastPct: -1
    Component.onCompleted: {
        lastNotes = NotificationService.notifications.length
        lastUpdates = UpdatesService.total
        lastPct = BatteryWatch.pct
    }
    function wants(ev) {
        const list = react.prism.pcfg && react.prism.pcfg.reactEvents
        if (!list || list.length === undefined) return true   // absent = all events on
        for (let i = 0; i < list.length; i++) if (list[i] === ev) return true
        return false
    }
    function go(ev, keys) { if (react.wants(ev)) react.prism.rollToKey(keys) }
    // the counters below only move while react is on: catch them up when it comes back (Focus ending), so a backlog of
    // notifications or updates that arrived meanwhile doesn't flash on the next unrelated change
    onOnChanged: if (on) {
        lastNotes = NotificationService.notifications.length
        lastUpdates = UpdatesService.total
        lastPct = BatteryWatch.pct
    }

    Connections {   // music: a new track, or playback starting
        target: MprisService
        enabled: react.on
        function onTitleChanged() { if (MprisService.hasPlayer && MprisService.playing) react.go("music", ["player", "visualizer", "lyrics"]) }
        function onPlayingChanged() { if (MprisService.playing) react.go("music", ["player", "visualizer", "lyrics"]) }
    }
    Connections {
        target: Hyprland
        enabled: react.on
        function onFocusedWorkspaceChanged() { react.go("workspace", ["workspaces", "overview", "layout"]) }
    }
    Connections {
        target: AudioService
        enabled: react.on
        function onVolumeChanged() { react.go("volume", ["volume"]) }
        function onMutedChanged() { react.go("volume", ["volume"]) }
    }
    Connections {
        target: NotificationService
        enabled: react.on
        function onNotificationsChanged() {
            const c = NotificationService.notifications.length
            if (c > react.lastNotes) react.go("notifications", ["notifications"])
            react.lastNotes = c
        }
    }
    Connections {   // power: plugged in / unplugged, and crossing 20 % and 10 % on battery
        target: BatteryWatch
        enabled: react.on
        function onDischargingChanged() { react.go("battery", ["battery"]) }
        function onPctChanged() {
            const p = BatteryWatch.pct, was = react.lastPct
            react.lastPct = p
            if (BatteryWatch.discharging && was >= 0 && ((was > 0.2 && p <= 0.2) || (was > 0.1 && p <= 0.1))) react.go("battery", ["battery"])
        }
    }
    Connections {
        target: NetworkService
        enabled: react.on
        function onConnectedChanged() { react.go("net", ["net"]) }
        function onSsidChanged() { if (NetworkService.connected) react.go("net", ["net"]) }
    }
    Connections {
        target: UpdatesService
        enabled: react.on
        function onTotalChanged() {
            if (UpdatesService.total > react.lastUpdates) react.go("updates", ["updates"])
            react.lastUpdates = UpdatesService.total
        }
    }
}
