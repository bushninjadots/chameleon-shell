pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "net/NetParse.js" as NP

// NetworkService — live network, Wi-Fi scan/connect, Bluetooth paired devices, VPNs, and /proc/net/dev rates.
// Uses nmcli / bluetoothctl via Quickshell Process and /proc/net/dev via FileView.
// Demand-gated (CH-A08): link / SSID follow `nmcli monitor` events; the 1s rate sampler runs only while
// rateUsers > 0 and the 15s status + Bluetooth probes only while scanUsers > 0 (held via components/NetDemand).
Singleton {
    id: root
    readonly property string toolDir: Quickshell.shellDir + "/tools"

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
    property int rateUsers: 0                  // consumers showing rxRate / txRate
    property int scanUsers: 0                  // consumers needing fresh Bluetooth / periodic link state
    onRateUsersChanged: if (rateUsers <= 0) { rxRate = 0; txRate = 0; _lastNet = null }   // no stale rates on reopen
    Component.onCompleted: { _pollNetwork(); _pollBt() }   // one status read at startup; events + demand after that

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
        running: root.rateUsers > 0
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
            const c = NP.netDev(text()), now = Date.now(), last = root._lastNet
            if (last) {
                const dt = (now - last.ts) / 1000.0
                const ok = dt > 0 && c.rx >= last.rx && c.tx >= last.tx
                root.rxRate = ok ? (c.rx - last.rx) / dt : 0
                root.txRate = ok ? (c.tx - last.tx) / dt : 0
            }
            root._lastNet = { rx: c.rx, tx: c.tx, ts: now }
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
        // unexpected exit (or nmcli missing) → backoff retry (3s, 6s, 12s…, cap 5); status still refreshes via the drawer polls meanwhile
        onRunningChanged: if (!running && root.nmMonitorRetries < 5) nmMonitorRetry.start()
        command: [Quickshell.shellDir + "/tools/pdeath-exec.sh", "nmcli", "monitor"]   // dies with the shell
        stdout: SplitParser {
            onRead: (line) => {
                if (line && line.trim().length > 0) { root.nmMonitorRetries = 0; nmEventDebounce.restart() }
            }
        }
    }

    property int nmMonitorRetries: 0
    Timer { id: nmMonitorRetry; interval: 3000 * Math.pow(2, root.nmMonitorRetries); onTriggered: { root.nmMonitorRetries++; if (!nmMonitorProc.running) nmMonitorProc.running = true } }
    Timer {
        id: nmEventDebounce
        interval: 350
        repeat: false
        onTriggered: root._pollNetwork()
    }

    Timer {
        interval: 15000
        running: root.scanUsers > 0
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
                const r = NP.nmStatus(text)
                root.connected = r.connected
                root.state = r.state
                if (!r.parsed) return            // unreadable status: keep wifiOn / ssid as they were
                root.wifiOn = r.wifiOn
                if (!r.connected) root.ssid = ""
            }
        }
    }

    Process {
        id: ssidProc
        command: [root.toolDir + "/net-probe.sh", "ssid"]
        stdout: StdioCollector {
            onStreamFinished: root.ssid = NP.ssid(text)
        }
    }

    // nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY → root.networks (parser: services/net/NetParse.js)
    function _parseWifiList(raw) { root.networks = NP.wifiList(raw, root._savedWifi) }

    Process {
        id: savedConnsProc
        command: ["nmcli", "-t", "-f", "TYPE,ACTIVE,NAME", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = NP.savedConns(text)
                root._savedWifi = r.saved
                root.vpns = r.vpns
                if (root.networks.length > 0)   // refresh saved flag on already-scanned networks
                    root.networks = root.networks.map(n => Object.assign({}, n, { saved: !!r.saved[n.ssid] }))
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
        running: root.scanUsers > 0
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
        command: [root.toolDir + "/net-probe.sh", "bt"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = NP.bluetooth(text)
                root.btOn = r.btOn
                root.btConnected = r.btConnected
                root.btDevices = r.devices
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
