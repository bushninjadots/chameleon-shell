import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "NetParse.js" as NP
import "NetActions.js" as NA

// NetBluetooth — NetworkService's Bluetooth backend (bluetoothctl via tools/net-probe.sh and NetActions):
// radio toggle, status polling, scan, pair, forget, connect/disconnect. The public state (btOn, btDevices,
// btBusyMac, the error strings …) stays on NetworkService (svc); this object only runs the processes.
Scope {
    id: bt
    required property var svc
    readonly property bool radioBusy: btToggleProc.running
    function setBt(on) {
        if (svc.btRadioBusy) return
        svc.lastError = ""; svc.btRadioError = ""
        btToggleProc.command = NA.btRadio(on); btToggleProc.running = true
    }
    function scanBt() {
        if (!svc.btOn || btScanProc.running) return
        svc.btDeviceError = ""; svc.btScanning = true
        btScanProc.running = true
    }
    function btPair(mac) {
        if (!mac || svc.btBusyMac || btPairProc.running) return
        svc.lastError = ""; svc.btDeviceError = ""; svc.btBusyMac = mac
        btPairProc.command = NA.btPair(svc.toolDir, mac)
        btPairProc.running = true
    }
    function btForget(mac) {
        if (!mac || svc.btBusyMac || btForgetProc.running) return
        svc.lastError = ""; svc.btDeviceError = ""; svc.btBusyMac = mac
        btForgetProc.command = NA.btForget(svc.toolDir, mac)
        btForgetProc.running = true
    }
    function btAction(mac, connect) {
        if (!mac || svc.btBusyMac || btDevProc.running) return
        svc.lastError = ""; svc.btDeviceError = ""; svc.btBusyMac = mac
        btDevProc.command = NA.bt(mac, connect)
        btDevProc.running = true
    }
    function poll() {
        if (!btStatusProc.running) btStatusProc.running = true
    }

    Timer {
        interval: Math.round(15000 * ContextProfile.pollScale)
        running: svc.scanUsers > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: bt.poll()
    }
    Timer {
        id: btRefreshTimer
        interval: 700
        repeat: false
        onTriggered: bt.poll()
    }
    Process {
        id: btStatusProc
        command: [svc.toolDir + "/net-probe.sh", "bt"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = NP.bluetooth(text)
                svc.btAvailable = /^\s*Powered:\s*(yes|no)/m.test(text)
                svc.btOn = r.btOn
                svc.btConnected = r.btConnected
                svc.btDevices = r.devices
                svc.btNearby = r.nearby || []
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
                svc.btRadioError = qsTr("Bluetooth change failed. Try again.")
                svc.lastError = btToggleProc._errOut || svc.btRadioError
            }
            btToggleProc._errOut = ""
            bt.poll()
            btRefreshTimer.restart()
        }
    }
    Process {
        id: btScanProc
        command: NA.btScan(svc.toolDir, 8)
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: btScanProc._errOut = text.trim() }
        onExited: (code) => {
            svc.btScanning = false
            svc.btDeviceError = code === 0 ? "" : qsTr("Bluetooth scan failed. Try again.")
            btScanProc._errOut = ""
            bt.poll()
            btRefreshTimer.restart()
        }
    }
    Process {
        id: btPairProc
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: btPairProc._errOut = text.trim() }
        onExited: (code) => {
            const mac = svc.btBusyMac
            svc.btBusyMac = ""
            if (code !== 0) svc.lastError = btPairProc._errOut || ("Bluetooth pairing failed (" + mac + ")")
            svc.btDeviceError = code === 0 ? "" : qsTr("Bluetooth pairing failed. Try again.")
            btPairProc._errOut = ""
            bt.poll()
            btRefreshTimer.restart()
        }
    }
    Process {
        id: btForgetProc
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: btForgetProc._errOut = text.trim() }
        onExited: (code) => {
            const mac = svc.btBusyMac
            svc.btBusyMac = ""
            if (code !== 0) svc.lastError = btForgetProc._errOut || ("Bluetooth remove failed (" + mac + ")")
            svc.btDeviceError = code === 0 ? "" : qsTr("Bluetooth remove failed. Try again.")
            btForgetProc._errOut = ""
            bt.poll()
            btRefreshTimer.restart()
        }
    }
    Process {
        id: btDevProc
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: btDevProc._errOut = text.trim() }
        onExited: (code) => {
            const mac = svc.btBusyMac
            svc.btBusyMac = ""
            if (code !== 0) svc.lastError = btDevProc._errOut || ("Bluetooth operation failed (" + mac + ")")
            svc.btDeviceError = code === 0 ? "" : qsTr("Bluetooth connection change failed. Try again.")
            btDevProc._errOut = ""
            bt.poll()
            btRefreshTimer.restart()
        }
    }
}
