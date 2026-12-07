pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "net/NetParse.js" as NP
import "net/NetActions.js" as NA

// NetworkService — live network, Wi-Fi scan/connect, Bluetooth, VPNs, /proc/net/dev rates.
// Demand-gated (CH-A08): link/SSID follow `nmcli monitor`; rates run while rateUsers > 0 and the
// 15s status/Bluetooth probes while scanUsers > 0 (held via components/NetDemand).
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
    property bool btAvailable: false
    property bool btConnected: false
    property bool wifiOn: false

    // ── Extended API for ConnectionsDrawer (CHAM-9) ─────────────────────────────────────────────────
    property var networks: []                  // [{ ssid, signal, security, secured, active, saved }]
    property bool scanning: false
    property string connectingSsid: ""
    property int connectingRequestId: 0
    property int _wifiRequestSequence: 0
    property var wifiConnectOutcome: ({ id: 0, target: "", error: "" })
    property var _queuedWifiConnect: null
    property bool wifiActionSettling: false
    property var btDevices: []                 // [{ mac, name, connected }]
    property var btNearby: []                  // [{ mac, name }] discovered but not paired
    property bool btScanning: false
    property string btBusyMac: ""
    property var vpns: []                      // [{ name, type, active }]
    property string vpnBusyName: ""
    property string lastError: ""
    readonly property bool wifiRadioBusy: wifiToggleProc.running
    readonly property bool btRadioBusy: btToggleProc.running
    property string wifiRadioError: ""
    property string btRadioError: ""
    property string vpnActionError: ""
    property string btDeviceError: ""
    property var _savedWifi: ({})
    property string _activeWifiUuid: ""; property string _activeWifiDevice: ""
    property int rateUsers: 0                  // consumers showing rxRate / txRate
    property int scanUsers: 0                  // consumers needing fresh Bluetooth / periodic link state
    onRateUsersChanged: if (rateUsers <= 0) { rxRate = 0; txRate = 0; _lastNet = null }   // no stale rates on reopen
    Component.onCompleted: { _pollNetwork(); _pollBt() }   // one status read at startup; events + demand after that

    function setWifi(on) {
        if (root.wifiRadioBusy) return
        root.lastError = ""; root.wifiRadioError = ""
        wifiToggleProc.command = NA.wifiRadio(on); wifiToggleProc.running = true
    }
    function setBt(on) {
        if (root.btRadioBusy) return
        root.lastError = ""; root.btRadioError = ""
        btToggleProc.command = NA.btRadio(on); btToggleProc.running = true
    }
    function refreshStatus() { root.lastError = ""; _pollNetwork(); _pollBt() }   // panel open: one status read, drop a stale error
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
        if (!targetSsid) return 0
        const request = { id: ++root._wifiRequestSequence, target: targetSsid,
                          password: (password !== undefined && password !== null) ? String(password) : "" }
        if (wifiConnectProc.running || root.wifiActionSettling) {
            // Stop the active request, but don't reuse its Process until its exited handler has captured its token.
            // Multiple clicks while it shuts down coalesce to the latest requested network.
            root._queuedWifiConnect = request
            wifiConnectProc._superseded = true
            wifiConnectProc.running = false
            return request.id
        }
        _startWifiConnect(request)
        return request.id
    }
    function _startWifiConnect(request) {
        root.lastError = ""
        root.connectingSsid = request.target
        root.connectingRequestId = request.id
        const pw = request.password
        const a = NA.connect(request.target, request.password, root._savedWifi && root._savedWifi[request.target], root.toolDir)
        wifiConnectProc._requestId = request.id
        wifiConnectProc._requestKind = "connect"
        wifiConnectProc._requestTarget = request.target
        wifiConnectProc._superseded = false
        wifiConnectProc._pendingPassword = pw
        wifiConnectProc.stdinEnabled = a.stdin
        wifiConnectProc.command = a.command
        wifiConnectProc.running = true
    }
    function disconnectWifi() {
        if (!root.ssid) return
        const request = { kind: "disconnect", target: root.ssid }
        root._queuedWifiConnect = request
        if (wifiConnectProc.running || root.wifiActionSettling) {
            wifiConnectProc._superseded = true
            wifiConnectProc.running = false
        } else {
            root._queuedWifiConnect = null
            _startWifiDisconnect(request.target)
        }
    }
    function _startWifiDisconnect(target) {
        root.lastError = ""; root.connectingSsid = target; root.connectingRequestId = 0
        wifiConnectProc._requestId = 0
        wifiConnectProc._requestKind = "disconnect"
        wifiConnectProc._requestTarget = target
        wifiConnectProc._superseded = false
        wifiConnectProc.stdinEnabled = false
        wifiConnectProc.command = NA.disconnect(root._activeWifiDevice, root._activeWifiUuid, target)
        wifiConnectProc.running = true
    }
    function _completeWifiAction(code, missingExitSignal) {
        if (!wifiConnectProc._requestKind) {
            root.wifiActionSettling = false
            wifiActionSettleTimer.stop()
            return
        }
        const requestId = wifiConnectProc._requestId
        const requestKind = wifiConnectProc._requestKind
        const target = wifiConnectProc._requestTarget
        const wasSuperseded = wifiConnectProc._superseded
        const error = missingExitSignal
            ? "Wi-Fi command stopped without an exit signal"
            : (code !== 0 ? (wifiConnectProc._errOut || ("Failed to connect to " + target)) : "")
        if (!wasSuperseded && requestKind === "connect" && root.connectingRequestId === requestId) {
            root.connectingSsid = ""
            root.connectingRequestId = 0
            if (error) root.lastError = error
            root.wifiConnectOutcome = { id: requestId, target, error }
        } else if (!wasSuperseded && requestKind === "disconnect") {
            root.connectingSsid = ""
            if (error) root.lastError = error
        }
        wifiConnectProc._errOut = ""
        wifiConnectProc._pendingPassword = ""
        wifiConnectProc._requestId = 0
        wifiConnectProc._requestKind = ""
        wifiConnectProc._requestTarget = ""
        root._pollNetwork()
        netRefreshTimer.restart()
        const next = root._queuedWifiConnect
        root._queuedWifiConnect = null
        root.wifiActionSettling = false
        if (next) {
            if (next.kind === "disconnect") root._startWifiDisconnect(next.target)
            else root._startWifiConnect(next)
        }
    }
    function btConnect(mac) { btAction(mac, true) }
    function btDisconnect(mac) { btAction(mac, false) }
    function scanBt() {
        if (!root.btOn || btScanProc.running) return
        root.btDeviceError = ""; root.btScanning = true
        btScanProc.running = true
    }
    function btPair(mac) {
        if (!mac || btPairProc.running) return
        root.lastError = ""; root.btDeviceError = ""; root.btBusyMac = mac
        btPairProc.command = NA.btPair(root.toolDir, mac)
        btPairProc.running = true
    }
    function btForget(mac) {
        if (!mac || btForgetProc.running) return
        root.lastError = ""; root.btDeviceError = ""; root.btBusyMac = mac
        btForgetProc.command = NA.btForget(root.toolDir, mac)
        btForgetProc.running = true
    }
    function btAction(mac, connect) {
        if (!mac || btDevProc.running) return
        root.lastError = ""; root.btDeviceError = ""; root.btBusyMac = mac
        btDevProc.command = NA.bt(mac, connect)
        btDevProc.running = true
    }
    function vpnToggle(name, currentlyActive, uuid) {
        if ((!name && !uuid) || vpnProc.running) return
        root.lastError = ""; root.vpnActionError = ""; root.vpnBusyName = name
        vpnProc.command = NA.vpn(name, currentlyActive, uuid)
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
            const r = NP.rates(root._lastNet, text(), Date.now())
            root.rxRate = r.rx; root.txRate = r.tx; root._lastNet = r.last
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
        // unexpected exit (or nmcli missing) → backoff retry (3s, 6s, 12s…, capped at 60s) that never gives up,
        // so a NetworkManager restart re-arms the event stream instead of leaving link state stale until a drawer opens.
        onRunningChanged: if (!running) nmMonitorRetry.start()
        command: [Quickshell.shellDir + "/tools/pdeath-exec.sh", "nmcli", "monitor"]   // dies with the shell
        stdout: SplitParser {
            onRead: (line) => {
                if (line && line.trim().length > 0) { root.nmMonitorRetries = 0; nmEventDebounce.restart() }
            }
        }
    }

    property int nmMonitorRetries: 0
    Timer {
        id: nmMonitorRetry
        interval: Math.min(3000 * Math.pow(2, Math.min(root.nmMonitorRetries, 5)), 60000)
        onTriggered: {
            root.nmMonitorRetries++
            root._pollNetwork()                 // keep the link state fresh while the event stream is down
            if (!nmMonitorProc.running) nmMonitorProc.running = true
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
                if (!r.parsed) return            // unreadable status: keep the previous state intact
                root.connected = r.connected
                root.state = r.state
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
        command: ["nmcli", "-t", "-f", "TYPE,ACTIVE,UUID,DEVICE,NAME", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = NP.savedConns(text)
                root._savedWifi = r.saved
                root._activeWifiUuid = r.activeWifi || ""; root._activeWifiDevice = r.activeWifiDevice || ""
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
        property int _requestId: 0
        property string _requestKind: ""
        property string _requestTarget: ""
        property bool _superseded: false
        property string _errOut: ""
        property string _pendingPassword: ""
        onRunningChanged: if (!running && _requestKind !== "") {
            root.wifiActionSettling = true
            wifiActionSettleTimer.restart()
        }
        stderr: StdioCollector { onStreamFinished: wifiConnectProc._errOut = text.trim() }
        onStarted: if (_pendingPassword.length > 0) { write(_pendingPassword + "\n"); _pendingPassword = "" }
        onExited: (code) => {
            wifiActionSettleTimer.stop()
            root._completeWifiAction(code, false)
        }
    }
    Timer {
        id: wifiActionSettleTimer
        interval: 1500
        repeat: false
        onTriggered: {
            if (!wifiConnectProc.running && root.wifiActionSettling)
                root._completeWifiAction(-1, true)
        }
    }

    Process {
        id: wifiToggleProc
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: wifiToggleProc._errOut = text.trim() }
        onExited: (code) => {
            if (code !== 0 || /fail|error/i.test(wifiToggleProc._errOut)) {
                root.wifiRadioError = qsTr("Wi-Fi change failed. Try again.")
                root.lastError = wifiToggleProc._errOut || root.wifiRadioError
            }
            wifiToggleProc._errOut = ""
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
            root.vpnActionError = code === 0 ? "" : qsTr("VPN change failed for %1. Try again.").arg(target)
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
                root.btAvailable = /^\s*Powered:\s*(yes|no)/m.test(text)
                root.btOn = r.btOn
                root.btConnected = r.btConnected
                root.btDevices = r.devices
                root.btNearby = r.nearby || []
            }
        }
    }
    Process {
        id: btToggleProc
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: btToggleProc._errOut = text.trim() }
        onExited: (code) => {
            // bluetoothctl exits 0 even when it prints "Failed to set power"; treat that as an error too.
            if (code !== 0 || /fail|error/i.test(btToggleProc._errOut)) {
                root.btRadioError = qsTr("Bluetooth change failed. Try again.")
                root.lastError = btToggleProc._errOut || root.btRadioError
            }
            btToggleProc._errOut = ""
            root._pollBt()
            btRefreshTimer.restart()
        }
    }
    Process {
        id: btScanProc
        command: NA.btScan(root.toolDir, 8)
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: btScanProc._errOut = text.trim() }
        onExited: (code) => {
            root.btScanning = false
            root.btDeviceError = code === 0 ? "" : qsTr("Bluetooth scan failed. Try again.")
            btScanProc._errOut = ""
            root._pollBt()
            btRefreshTimer.restart()
        }
    }
    Process {
        id: btPairProc
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: btPairProc._errOut = text.trim() }
        onExited: (code) => {
            const mac = root.btBusyMac
            root.btBusyMac = ""
            if (code !== 0) root.lastError = btPairProc._errOut || ("Bluetooth pairing failed (" + mac + ")")
            root.btDeviceError = code === 0 ? "" : qsTr("Bluetooth pairing failed. Try again.")
            btPairProc._errOut = ""
            root._pollBt()
            btRefreshTimer.restart()
        }
    }
    Process {
        id: btForgetProc
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: btForgetProc._errOut = text.trim() }
        onExited: (code) => {
            const mac = root.btBusyMac
            root.btBusyMac = ""
            if (code !== 0) root.lastError = btForgetProc._errOut || ("Bluetooth remove failed (" + mac + ")")
            root.btDeviceError = code === 0 ? "" : qsTr("Bluetooth remove failed. Try again.")
            btForgetProc._errOut = ""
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
            root.btDeviceError = code === 0 ? "" : qsTr("Bluetooth connection change failed. Try again.")
            btDevProc._errOut = ""
            root._pollBt()
            btRefreshTimer.restart()
        }
    }
}
