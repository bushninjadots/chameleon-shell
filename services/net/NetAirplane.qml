import QtQuick
import Quickshell
import Quickshell.Io

// NetAirplane — NetworkService's airplane mode: every radio soft-blocked through tools/rfkill.sh (status|on|off).
// State (airplane, airplaneHard, airplaneError) stays on NetworkService (svc); this object only runs the process.
// After a switch the Wi-Fi / Bluetooth state is re-read, since both radios just changed (chameleon-j92).
Scope {
    id: air
    required property var svc
    readonly property bool busy: proc.running === true   // undefined while a reload tears the Process down
    function poll() { if (!proc.running) { proc.command = [svc.toolDir + "/rfkill.sh", "status"]; proc.running = true } }
    function set(on) {
        if (proc.running) return
        svc.airplaneError = ""
        proc.command = [svc.toolDir + "/rfkill.sh", on ? "on" : "off"]
        proc._switched = true
        proc.running = true
    }
    Process {
        id: proc
        property bool _switched: false
        stdout: StdioCollector {
            onStreamFinished: {
                try { const s = JSON.parse(text.trim().split("\n").pop()); air.svc.airplane = !!s.airplane; air.svc.airplaneHard = !!s.hard }
                catch (e) {}
            }
        }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) air.svc.airplaneError = text.trim().split("\n").pop() }
        onExited: code => {
            if (code === 3) air.svc.airplaneError = "[!] rfkill missing"
            if (proc._switched) { proc._switched = false; air.svc.refreshStatus() }
        }
    }
}
