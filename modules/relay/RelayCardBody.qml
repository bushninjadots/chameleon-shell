import QtQuick
import QtQuick.Shapes
import Quickshell.Io
import Quickshell.Services.UPower
import qs.services
import "RelayGeom.js" as RG

// RelayCardBody — the content of each holo card, built only for the card that is open (Loader per key):
//   time · sys (48 s CPU trace) · pwr (battery cell) · audio (track, lyric, volume slider) · net · msg · mem (RAM).
// Each card ends with what a click on its readout opens (the Control Hub panel), when it opens one.
Column {
    id: root

    required property var host
    property string key: ""
    spacing: 0

    readonly property string title: ({ time: "LOCAL TIME", sys: "SYSTEM LOAD · 48S", pwr: "POWER CELL", audio: "AUDIO // OUTPUT",
                                       net: "NETWORK LINK", msg: "MESSAGES", mem: "MEMORY" })[key] || ""
    readonly property string opens: ({ sys: "SYSTEM", pwr: "CONTROL HUB", audio: "MUSIC", net: "WI-FI", mem: "SYSTEM", msg: "NOTIFICATIONS" })[key] || ""
    Text {
        text: root.title
        bottomPadding: 10
        color: Theme.signal
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeSm
        font.weight: Font.Medium
        font.letterSpacing: 2
    }
    Loader {
        width: root.width
        sourceComponent: ({ time: timeC, sys: sysC, pwr: pwrC, audio: audioC, net: netC, msg: msgC, mem: memC })[root.key] || null
    }
    Text {
        visible: root.opens !== ""
        topPadding: 8
        text: (root.key === "audio" ? "MUSIC › OR RIGHT CLICK" : "CLICK") + " → " + root.opens
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeXs
        font.letterSpacing: 1.4
    }

    Component {
        id: timeC
        Column {
            id: tc
            width: root.width
            property string uptime: "--"
            FileView {
                path: "/proc/uptime"
                blockLoading: true
                printErrors: false
                onLoaded: tc.uptime = RG.fmtDuration(parseFloat(text()))
            }
            RelayCardRow { k: "DATE"; v: Qt.formatDate(root.host.now, "ddd dd MMM yyyy") }
            RelayCardRow { k: "UTC"; v: root.host.now.toISOString().slice(11, 16) }
            RelayCardRow { k: "UPTIME"; v: tc.uptime }
        }
    }
    Component {
        id: sysC
        Column {
            width: root.width
            Shape {
                width: parent.width; height: 50
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: Theme.nominal
                    strokeWidth: 1.2
                    fillColor: "transparent"
                    PathPolyline {
                        path: {
                            const h = root.host.cpuHist, n = h.length, w = root.width
                            if (n < 2) return [Qt.point(0, 49), Qt.point(w, 49)]
                            return h.map((v, i) => Qt.point(i * w / (n - 1), 49 - v * 48))
                        }
                    }
                }
            }
            Item { width: 1; height: 6 }
            RelayCardRow { k: "CPU"; v: Math.round(SystemStats.cpu * 100) + "%" }
            RelayCardRow { k: "MEMORY"; v: Math.round(SystemStats.mem * 100) + "%" }
            RelayCardRow { k: "TEMP"; v: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°C" : "--" }
            RelayCardRow { k: "WINDOWS"; v: String((Hypr.clients || []).length) }
        }
    }
    Component {
        id: pwrC
        Column {
            id: pc
            width: root.width
            readonly property var dev: BatteryWatch.device
            readonly property int pct: root.host.batteryPresent ? Math.round(root.host.battery * 100) : -1
            Rectangle {
                width: parent.width; height: 10
                color: root.host.dimInk
                Rectangle { width: parent.width * Math.max(0, pc.pct) / 100; height: parent.height; color: Theme.signal }
            }
            Item { width: 1; height: 4 }
            RelayCardRow { k: "CHARGE"; v: pc.pct < 0 ? "NO BATTERY" : pc.pct + "%" }
            RelayCardRow {
                k: "STATE"
                v: pc.pct < 0 ? "AC MAINS" : root.host.charging ? "CHARGING"
                   : BatteryWatch.discharging ? "DISCHARGING" : "FULL / IDLE"
                valueColor: root.host.critical ? Theme.warning : Theme.text
            }
            RelayCardRow {
                visible: pc.pct >= 0
                k: "EST."
                v: !pc.dev ? "--" : root.host.charging ? RG.fmtDuration(pc.dev.timeToFull) + " TO FULL"
                   : BatteryWatch.discharging ? RG.fmtDuration(pc.dev.timeToEmpty) + " LEFT" : "--"
            }
        }
    }
    Component {
        id: audioC
        Column {
            width: root.width
            RelayCardRow { k: "TRACK"; v: MprisService.hasPlayer ? MprisService.title : "NO SIGNAL" }
            RelayCardRow { visible: MprisService.artist !== ""; k: "ARTIST"; v: MprisService.artist }
            RelayCardRow { k: "STATE"; v: MprisService.playing ? "LIVE" : MprisService.hasPlayer ? "PAUSED" : "IDLE" }
            RelayCardRow { visible: LyricsService.current !== ""; k: "LYRIC"; v: LyricsService.current }
            RelaySlider {
                label: qsTr("Volume")
                value: AudioService.volume
                onMoved: v => AudioService.setVolume(v)
            }
            RelayCardRow { k: "VOLUME"; v: AudioService.muted ? "MUTED" : Math.round(AudioService.volume * 100) + "%" }
        }
    }
    Component {
        id: netC
        Column {
            width: root.width
            RelayCardRow {
                k: "LINK"
                v: NetworkService.state === "ok" ? "ONLINE" : NetworkService.state === "limited" ? "LIMITED" : "OFFLINE"
                valueColor: NetworkService.state === "ok" ? Theme.nominal : Theme.text
            }
            RelayCardRow { k: "SSID"; v: NetworkService.ssid || "--" }
            RelayCardRow { k: "RX"; v: RG.fmtRate(NetworkService.rxRate) }
            RelayCardRow { k: "TX"; v: RG.fmtRate(NetworkService.txRate) }
            RelayCardRow { k: "BLUETOOTH"; v: !NetworkService.btAvailable ? "N/A" : NetworkService.btOn ? (NetworkService.btConnected ? "LINKED" : "ON") : "OFF" }
        }
    }
    Component {
        id: msgC
        Column {
            width: root.width
            Repeater {
                model: NotificationService.activeNotifications.slice(0, 4)
                RelayCardRow {
                    required property var modelData
                    k: String(modelData.appName || "APP").slice(0, 10)
                    v: modelData.summary || ""
                }
            }
            RelayCardRow { visible: NotificationService.unreadCount === 0; k: "INBOX"; v: "EMPTY" }
            RelayCardRow { k: "FOCUS LOCK"; v: NotificationService.dnd ? "ON" : "OFF"; valueColor: NotificationService.dnd ? Theme.signal : Theme.text }
        }
    }
    Component {
        id: memC
        Column {
            width: root.width
            Rectangle {
                width: parent.width; height: 10
                color: root.host.dimInk
                Rectangle { width: parent.width * Math.max(0, Math.min(1, SystemStats.mem)); height: parent.height; color: Theme.signal }
            }
            Item { width: 1; height: 4 }
            RelayCardRow { k: "USED"; v: Math.round(SystemStats.mem * 100) + "%" }
            RelayCardRow { k: "IN USE"; v: SystemStats.memTotalGiB > 0 ? SystemStats.memUsedGiB.toFixed(1) + " / " + SystemStats.memTotalGiB.toFixed(1) + " GIB" : "--" }
        }
    }
}
