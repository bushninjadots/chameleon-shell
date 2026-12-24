pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "net/NetParse.js" as NP
import "net/NetActions.js" as NA
import "net"

// NetworkService — live network, Wi-Fi scan/connect, Bluetooth, VPNs, airplane mode (rfkill), /proc/net/dev rates.
// Demand-gated (CH-A08): link/SSID follow `nmcli monitor`; rates run while rateUsers > 0 and the
// 15s status/Bluetooth probes while scanUsers > 0 (held via components/NetDemand).
Singleton {
    id: root
    readonly property string toolDir: Quickshell.shellDir + "/tools"
    // ── Core public API (preserved from CHAM-3) ─────────────────────────────────────────────────────
    property bool connected: false
    property string state: "offline"           // "ok" | "offline" | "limited"
    property string ssid: ""
    property bool wired: false                 // the link is a cable (no Wi-Fi connection is active)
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
    readonly property bool btRadioBusy: bt.radioBusy
    property string wifiRadioError: ""
    property string btRadioError: ""
    property string vpnActionError: ""
    property string btDeviceError: ""
    property bool airplane: false              // every radio soft-blocked (rfkill); airplaneHard: a hardware switch is off
    property bool airplaneHard: false
    property string airplaneError: ""
    readonly property bool airplaneBusy: air.busy
    property var _savedWifi: ({})
    property string _activeWifiUuid: ""; property string _activeWifiDevice: ""
    property int rateUsers: 0                  // consumers showing rxRate / txRate
    property int scanUsers: 0                  // consumers needing fresh Bluetooth / periodic link state
    Component.onCompleted: { _pollNetwork(); _pollBt(); air.poll() }   // one status read at startup; events + demand after that

    function setWifi(on) {
        if (root.wifiRadioBusy) return
        root.lastError = ""; root.wifiRadioError = ""
        wifiToggleProc.command = NA.wifiRadio(on); wifiToggleProc.running = true
    }
    function setBt(on) { bt.setBt(on) }
    function setAirplane(on) { air.set(on) }
    function refreshStatus() { root.lastError = ""; _pollNetwork(); _pollBt(); air.poll() }   // panel open: one status read, drop a stale error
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
    function scanBt() { bt.scanBt() }
    function btPair(mac) { bt.btPair(mac) }
    function btForget(mac) { bt.btForget(mac) }
    function btAction(mac, connect) { bt.btAction(mac, connect) }
    function vpnToggle(name, currentlyActive, uuid) { vpn.toggle(name, currentlyActive, uuid) }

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
        interval: Math.round(15000 * ContextProfile.pollScale)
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
            if (root.scanUsers > 0) {
                if (!savedConnsProc.running) savedConnsProc.running = true
                if (!wifiQuickScanProc.running) wifiQuickScanProc.running = true
            }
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
                if (!r.connected) { root.ssid = ""; root.wired = false }
            }
        }
    }

    Process {
        id: ssidProc
        command: [root.toolDir + "/net-probe.sh", "ssid"]
        stdout: StdioCollector {
            onStreamFinished: { root.ssid = NP.ssid(text); root.wired = NP.wired(text) }
        }
    }

    // nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY → root.networks (parser: services/net/NetParse.js)
    // a list that lands while a panel opens waits for it to settle: filling the rows takes several frames
    property var _heldWifi: null
    function _parseWifiList(raw) { if (Ui.moving > 0) root._heldWifi = raw; else { root._heldWifi = null; root.networks = NP.wifiList(raw, root._savedWifi) } }
    Connections { target: Ui; function onMovingChanged() { if (Ui.moving === 0 && root._heldWifi !== null) root._parseWifiList(root._heldWifi) } }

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
    function _refreshSaved() { if (!savedConnsProc.running) savedConnsProc.running = true }
    NetVpn { id: vpn; svc: root }
    NetRates { svc: root }
    // ── Bluetooth: processes live in net/NetBluetooth.qml; state stays here ──────────────────────────
    function _pollBt() { bt.poll() }
    NetBluetooth { id: bt; svc: root }
    NetAirplane { id: air; svc: root }
}
