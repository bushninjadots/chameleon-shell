import QtQuick
import Quickshell.Hyprland
import qs.services
import "CyberMath.js" as CM

// CyberLog — the telemetry deck's EVENT LOG (sandbox log()): real compositor, notification, audio and DND events,
// newest first, 40 kept. Listens only while the rail is live.
QtObject {
    id: lg
    property bool live: true
    property var events: []                    // [{ t, tag, msg, n }]
    property int serial: 0

    function log(tag, msg) {
        const d = new Date()
        lg.serial++
        const e = { t: CM.pad2(d.getHours()) + ":" + CM.pad2(d.getMinutes()) + ":" + CM.pad2(d.getSeconds()), tag: tag, msg: String(msg).toUpperCase(), n: lg.serial }
        lg.events = [e].concat(lg.events.slice(0, 39))
    }

    property Connections _hypr: Connections {
        target: Hyprland
        enabled: lg.live
        function onRawEvent(e) {
            const f = String(e.data || "").split(",")
            if (e.name === "workspace") lg.log("WS", "SECTOR " + CM.pad2(f[0]) + " ENGAGED")
            else if (e.name === "openwindow") lg.log("PROC", (f[2] || "WINDOW") + " SPAWNED")
            else if (e.name === "closewindow") lg.log("PROC", "0x" + (f[0] || "?").slice(-6) + " TERMINATED")
            else if (e.name === "movewindow") lg.log("PROC", "0x" + (f[0] || "?").slice(-6) + " RELOCATED > " + CM.pad2(f[1]))
            else if (e.name === "monitoradded") lg.log("SYS", "DISPLAY " + f[0] + " ONLINE")
        }
    }
    property int _lastNotif: -1
    property Connections _notif: Connections {
        target: NotificationService
        enabled: lg.live
        function onNotificationsChanged() {
            const n = (NotificationService.notifications || [])[0]
            if (!n || n.id === lg._lastNotif) return
            lg._lastNotif = n.id
            lg.log("MSG", (n.appName || "APP") + ": " + (n.summary || ""))
        }
        function onDndChanged() { lg.log("SYS", "DND " + (NotificationService.dnd ? "ON" : "OFF")) }
    }
    property Timer _volT: Timer { interval: 400; onTriggered: lg.log("AUD", AudioService.muted ? "MUTED" : "LEVEL " + Math.round(AudioService.volume * 100)) }
    property Connections _aud: Connections {
        target: AudioService
        enabled: lg.live
        function onVolumeChanged() { lg._volT.restart() }
        function onMutedChanged() { lg._volT.restart() }
    }
    property Connections _net: Connections {
        target: NetworkService
        enabled: lg.live
        function onStateChanged() { lg.log("NET", "LINK " + NetworkService.state + (NetworkService.ssid ? " // " + NetworkService.ssid : "")) }
    }
}
