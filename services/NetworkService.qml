pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// NetworkService — live network & Bluetooth state + /proc/net/dev throughput rates.
// Uses nmcli / bluetoothctl via Quickshell Process and /proc/net/dev via FileView (1s).
Singleton {
    id: root

    // Public API (matches AGENTS.md work split)
    property bool connected: false
    property string state: "offline"           // "ok" | "offline" | "limited"
    property string ssid: ""
    property real rxRate: 0                    // bytes/s across non-loopback interfaces
    property real txRate: 0                    // bytes/s across non-loopback interfaces
    property bool btOn: false
    property bool btConnected: false
    property bool wifiOn: false

    function setWifi(on) {
        wifiToggleProc.running = false
        wifiToggleProc.command = ["nmcli", "radio", "wifi", on ? "on" : "off"]
        wifiToggleProc.running = true
    }

    function setBt(on) {
        btToggleProc.running = false
        btToggleProc.command = ["bluetoothctl", "power", on ? "on" : "off"]
        btToggleProc.running = true
    }

    // ── /proc/net/dev throughput (every 1s) ─────────────────────────────────────────────────────────
    property var _lastNet: null

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: netDevFile.reload()
    }

    FileView {
        id: netDevFile
        path: "/proc/net/dev"
        blockLoading: true
        printErrors: false
        onLoaded: {
            const lines = text().split("\n")
            let rx = 0
            let tx = 0
            for (let i = 2; i < lines.length; i++) {
                const line = lines[i]
                const colon = line.indexOf(":")
                if (colon < 0) continue
                const iface = line.slice(0, colon).trim()
                if (!iface || iface === "lo") continue
                const cols = line.slice(colon + 1).trim().split(/\s+/)
                if (cols.length < 9) continue
                rx += Number(cols[0]) || 0
                tx += Number(cols[8]) || 0
            }
            const now = Date.now()
            if (root._lastNet) {
                const dt = (now - root._lastNet.ts) / 1000.0
                if (dt > 0 && rx >= root._lastNet.rx && tx >= root._lastNet.tx) {
                    root.rxRate = (rx - root._lastNet.rx) / dt
                    root.txRate = (tx - root._lastNet.tx) / dt
                } else {
                    root.rxRate = 0
                    root.txRate = 0
                }
            }
            root._lastNet = { rx: rx, tx: tx, ts: now }
        }
    }

    // ── nmcli status + SSID polling ─────────────────────────────────────────────────────────────────
    function _pollNetwork() {
        if (!nmStatusProc.running) nmStatusProc.running = true
        if (!ssidProc.running) ssidProc.running = true
    }

    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root._pollNetwork()
    }

    Timer {
        id: netRefreshTimer
        interval: 450
        repeat: false
        onTriggered: root._pollNetwork()
    }

    Process {
        id: nmStatusProc
        command: ["nmcli", "-t", "-f", "STATE,CONNECTIVITY,WIFI", "general", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = text.trim().split("\n")[0] || ""
                const parts = line.split(":")
                if (parts.length < 2) {
                    root.connected = false
                    root.state = "offline"
                    return
                }
                const st = (parts[0] || "").trim().toLowerCase()
                const conn = (parts[1] || "").trim().toLowerCase()
                const wifi = (parts[2] || "").trim().toLowerCase()
                root.wifiOn = (wifi === "enabled")

                if (st.indexOf("connected") === 0) {
                    root.connected = true
                    if (conn === "limited" || conn === "portal" || st.indexOf("local") >= 0 || st.indexOf("site") >= 0) {
                        root.state = "limited"
                    } else {
                        root.state = "ok"
                    }
                } else {
                    root.connected = false
                    root.state = "offline"
                    root.ssid = ""
                }
            }
        }
    }

    Process {
        id: ssidProc
        command: [
            "sh", "-c",
            "nmcli -t -f ACTIVE,SSID dev wifi list --rescan no 2>/dev/null | sed -n 's/^yes://p' | head -n1; echo '---'; nmcli -t -f TYPE,NAME connection show --active 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const sections = text.split("\n---\n")
                const wifiSsid = (sections[0] || "").trim()
                if (wifiSsid.length > 0) {
                    root.ssid = wifiSsid
                    return
                }
                const activeLines = (sections[1] || "").trim().split("\n")
                let fallback = ""
                for (let i = 0; i < activeLines.length; i++) {
                    const l = activeLines[i]
                    const idx = l.indexOf(":")
                    if (idx < 0) continue
                    const type = l.slice(0, idx).trim()
                    const name = l.slice(idx + 1).trim()
                    if (type === "loopback" || type === "bridge" || type === "tun") continue
                    if (type === "802-11-wireless") {
                        root.ssid = name
                        return
                    }
                    if (!fallback && name) fallback = name
                }
                root.ssid = fallback
            }
        }
    }

    Process {
        id: wifiToggleProc
        onExited: {
            root._pollNetwork()
            netRefreshTimer.restart()
        }
    }

    // ── Bluetooth polling + toggle (bluetoothctl) ───────────────────────────────────────────────────
    function _pollBt() {
        if (!btStatusProc.running) btStatusProc.running = true
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root._pollBt()
    }

    Timer {
        id: btRefreshTimer
        interval: 600
        repeat: false
        onTriggered: root._pollBt()
    }

    Process {
        id: btStatusProc
        command: [
            "sh", "-c",
            "bluetoothctl show 2>/dev/null | grep -m1 'Powered:'; echo '---'; bluetoothctl devices Connected 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const sections = text.split("\n---\n")
                const poweredLine = (sections[0] || "").trim()
                root.btOn = poweredLine.indexOf("yes") >= 0

                const devLines = (sections[1] || "").trim().split("\n")
                let anyConnected = false
                for (let i = 0; i < devLines.length; i++) {
                    if (devLines[i].indexOf("Device ") === 0) {
                        anyConnected = true
                        break
                    }
                }
                root.btConnected = root.btOn && anyConnected
            }
        }
    }

    Process {
        id: btToggleProc
        onExited: {
            root._pollBt()
            btRefreshTimer.restart()
        }
    }
}
