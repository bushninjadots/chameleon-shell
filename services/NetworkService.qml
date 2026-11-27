pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// NetworkService — live network, Wi-Fi scan/connect, Bluetooth paired devices, VPNs, and /proc/net/dev rates.
// Uses nmcli / bluetoothctl via Quickshell Process and /proc/net/dev via FileView (1s).
Singleton {
    id: root

    // ── Core public API (preserved from CHAM-3) ─────────────────────────────────────────────────────
    property bool connected: false
    property string state: "offline"           // "ok" | "offline" | "limited"
    property string ssid: ""
    property real rxRate: 0                    // bytes/s across non-loopback interfaces
    property real txRate: 0                    // bytes/s across non-loopback interfaces
    property bool btOn: false
    property bool btConnected: false
    property bool wifiOn: false

    // ── Extended API for ConnectionsDrawer (CHAM-9) ─────────────────────────────────────────────────
    property var networks: []                  // [{ ssid, signal, security, secured, active, saved }]
    property bool scanning: false
    property string connectingSsid: ""
    property var btDevices: []                 // [{ mac, name, connected }]
    property string btBusyMac: ""
    property var vpns: []                      // [{ name, type, active }]
    property string vpnBusyName: ""
    property string lastError: ""

    property var _savedWifi: ({})

    function setWifi(on) {
        root.lastError = ""
        wifiToggleProc.running = false
        wifiToggleProc.command = ["nmcli", "radio", "wifi", on ? "on" : "off"]
        wifiToggleProc.running = true
    }

    function setBt(on) {
        root.lastError = ""
        btToggleProc.running = false
        btToggleProc.command = ["bluetoothctl", "power", on ? "on" : "off"]
        btToggleProc.running = true
    }

    function refresh() {
        _pollNetwork()
        _pollBt()
        if (!savedConnsProc.running) savedConnsProc.running = true
        if (!wifiQuickScanProc.running) wifiQuickScanProc.running = true
    }

    function scan() {
        root.lastError = ""
        if (!savedConnsProc.running) savedConnsProc.running = true
        if (!wifiRescanProc.running) {
            root.scanning = true
            wifiRescanProc.running = true
        }
    }

    function connect(targetSsid, password) {
        if (!targetSsid) return
        root.lastError = ""
        root.connectingSsid = targetSsid
        wifiConnectProc.running = false
        const pw = (password !== undefined && password !== null) ? String(password) : ""
        if (pw.length > 0) {
            wifiConnectProc.command = ["nmcli", "device", "wifi", "connect", targetSsid, "password", pw]
        } else if (root._savedWifi && root._savedWifi[targetSsid]) {
            wifiConnectProc.command = ["nmcli", "connection", "up", targetSsid]
        } else {
            wifiConnectProc.command = ["nmcli", "device", "wifi", "connect", targetSsid]
        }
        wifiConnectProc.running = true
    }

    function disconnectWifi() {
        if (!root.ssid) return
        root.lastError = ""
        root.connectingSsid = root.ssid
        wifiConnectProc.running = false
        wifiConnectProc.command = ["nmcli", "connection", "down", root.ssid]
        wifiConnectProc.running = true
    }

    function btConnect(mac) {
        if (!mac) return
        root.lastError = ""
        root.btBusyMac = mac
        btDevProc.running = false
        btDevProc.command = ["bluetoothctl", "connect", mac]
        btDevProc.running = true
    }

    function btDisconnect(mac) {
        if (!mac) return
        root.lastError = ""
        root.btBusyMac = mac
        btDevProc.running = false
        btDevProc.command = ["bluetoothctl", "disconnect", mac]
        btDevProc.running = true
    }

    function vpnToggle(name, currentlyActive) {
        if (!name) return
        root.lastError = ""
        root.vpnBusyName = name
        vpnProc.running = false
        vpnProc.command = ["nmcli", "connection", currentlyActive ? "down" : "up", name]
        vpnProc.running = true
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

    // Event-driven NetworkManager monitor + gentle fallback timer (keeps background CPU near zero)
    Process {
        id: nmMonitorProc
        running: true
        command: ["nmcli", "monitor"]
        stdout: SplitParser {
            onRead: (line) => {
                if (line && line.trim().length > 0) nmEventDebounce.restart()
            }
        }
    }

    Timer {
        id: nmEventDebounce
        interval: 350
        repeat: false
        onTriggered: root._pollNetwork()
    }

    Timer {
        interval: 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root._pollNetwork()
    }

    Timer {
        id: netRefreshTimer
        interval: 600
        repeat: false
        onTriggered: {
            root._pollNetwork()
            if (!savedConnsProc.running) savedConnsProc.running = true
            if (!wifiQuickScanProc.running) wifiQuickScanProc.running = true
        }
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

    // Parse nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY output safely (handles escaped colons \:)
    function _parseWifiList(raw) {
        const lines = (raw || "").split("\n")
        const bySsid = {}
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i]
            if (!line || line.length < 3) continue
            // Split on unescaped colons
            const cols = []
            let cur = ""
            for (let j = 0; j < line.length; j++) {
                if (line[j] === "\\" && j + 1 < line.length && line[j + 1] === ":") {
                    cur += ":"
                    j++
                } else if (line[j] === ":") {
                    cols.push(cur)
                    cur = ""
                } else {
                    cur += line[j]
                }
            }
            cols.push(cur)
            if (cols.length < 4) continue
            const active = cols[0].trim() === "*"
            const ssid = cols[1].trim()
            if (!ssid) continue
            const sig = Math.max(0, Math.min(100, parseInt(cols[2]) || 0))
            const sec = cols[3].trim()
            const secured = sec.length > 0 && sec !== "--"
            const saved = !!(root._savedWifi && root._savedWifi[ssid])
            const prev = bySsid[ssid]
            if (!prev || active || (!prev.active && sig > prev.signal)) {
                bySsid[ssid] = {
                    ssid: ssid,
                    signal: prev ? Math.max(sig, prev.signal) : sig,
                    security: sec === "--" ? "" : sec,
                    secured: secured,
                    active: active || (prev ? prev.active : false),
                    saved: saved
                }
            }
        }
        const arr = Object.keys(bySsid).map(k => bySsid[k])
        arr.sort((a, b) => {
            if (a.active !== b.active) return a.active ? -1 : 1
            return b.signal - a.signal
        })
        root.networks = arr
    }

    Process {
        id: savedConnsProc
        command: ["nmcli", "-t", "-f", "TYPE,ACTIVE,NAME", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                const saved = {}
                const vpnList = []
                for (let i = 0; i < lines.length; i++) {
                    const l = lines[i]
                    const i1 = l.indexOf(":")
                    if (i1 < 0) continue
                    const i2 = l.indexOf(":", i1 + 1)
                    if (i2 < 0) continue
                    const type = l.slice(0, i1).trim()
                    const active = l.slice(i1 + 1, i2).trim() === "yes"
                    const name = l.slice(i2 + 1).replace(/\\:/g, ":").trim()
                    if (!name) continue
                    if (type === "802-11-wireless") {
                        saved[name] = true
                    } else if (type === "vpn" || type === "wireguard") {
                        vpnList.push({ name: name, type: type === "wireguard" ? "WG" : "VPN", active: active })
                    }
                }
                root._savedWifi = saved
                vpnList.sort((a, b) => (a.active !== b.active ? (a.active ? -1 : 1) : a.name.localeCompare(b.name)))
                root.vpns = vpnList
                // Refresh saved flag on already-scanned networks
                if (root.networks.length > 0) {
                    root.networks = root.networks.map(n => Object.assign({}, n, { saved: !!saved[n.ssid] }))
                }
            }
        }
    }

    Process {
        id: wifiQuickScanProc
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "no"]
        stdout: StdioCollector {
            onStreamFinished: root._parseWifiList(text)
        }
    }

    Process {
        id: wifiRescanProc
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "yes"]
        stdout: StdioCollector {
            onStreamFinished: root._parseWifiList(text)
        }
        onExited: root.scanning = false
    }

    Process {
        id: wifiConnectProc
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: wifiConnectProc._errOut = text.trim() }
        onExited: (code) => {
            const target = root.connectingSsid
            root.connectingSsid = ""
            if (code !== 0) {
                root.lastError = wifiConnectProc._errOut || ("Failed to connect to " + target)
            }
            wifiConnectProc._errOut = ""
            root._pollNetwork()
            netRefreshTimer.restart()
        }
    }

    Process {
        id: wifiToggleProc
        onExited: {
            root._pollNetwork()
            netRefreshTimer.restart()
        }
    }

    Process {
        id: vpnProc
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: vpnProc._errOut = text.trim() }
        onExited: (code) => {
            const target = root.vpnBusyName
            root.vpnBusyName = ""
            if (code !== 0) root.lastError = vpnProc._errOut || ("VPN error: " + target)
            vpnProc._errOut = ""
            if (!savedConnsProc.running) savedConnsProc.running = true
            root._pollNetwork()
        }
    }

    // ── Bluetooth polling + paired devices + connect/disconnect (bluetoothctl) ──────────────────────
    function _pollBt() {
        if (!btStatusProc.running) btStatusProc.running = true
    }

    Timer {
        interval: 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root._pollBt()
    }

    Timer {
        id: btRefreshTimer
        interval: 700
        repeat: false
        onTriggered: root._pollBt()
    }

    Process {
        id: btStatusProc
        command: [
            "sh", "-c",
            "bluetoothctl show 2>/dev/null | grep -m1 'Powered:'; echo '---'; bluetoothctl devices Connected 2>/dev/null; echo '---'; bluetoothctl devices Paired 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const sections = text.split("\n---\n")
                const poweredLine = (sections[0] || "").trim()
                root.btOn = poweredLine.indexOf("yes") >= 0

                const connMap = {}
                const connLines = (sections[1] || "").trim().split("\n")
                let anyConnected = false
                for (let i = 0; i < connLines.length; i++) {
                    const m = connLines[i].match(/^Device\s+([0-9A-Fa-f:]{17})\s+(.*)$/)
                    if (m) {
                        connMap[m[1]] = m[2].trim() || m[1]
                        anyConnected = true
                    }
                }
                root.btConnected = root.btOn && anyConnected

                const devs = []
                const seen = {}
                const pairedLines = (sections[2] || "").trim().split("\n")
                for (let i = 0; i < pairedLines.length; i++) {
                    const m = pairedLines[i].match(/^Device\s+([0-9A-Fa-f:]{17})\s+(.*)$/)
                    if (m) {
                        const mac = m[1]
                        seen[mac] = true
                        devs.push({
                            mac: mac,
                            name: m[2].trim() || mac,
                            connected: !!connMap[mac]
                        })
                    }
                }
                // Include any connected device even if not returned by Paired
                for (const mac in connMap) {
                    if (!seen[mac]) devs.push({ mac: mac, name: connMap[mac], connected: true })
                }
                devs.sort((a, b) => (a.connected !== b.connected ? (a.connected ? -1 : 1) : a.name.localeCompare(b.name)))
                root.btDevices = devs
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

    Process {
        id: btDevProc
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: btDevProc._errOut = text.trim() }
        onExited: (code) => {
            const mac = root.btBusyMac
            root.btBusyMac = ""
            if (code !== 0) root.lastError = btDevProc._errOut || ("Bluetooth operation failed (" + mac + ")")
            btDevProc._errOut = ""
            root._pollBt()
            btRefreshTimer.restart()
        }
    }
}
