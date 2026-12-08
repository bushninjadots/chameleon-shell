import QtQuick
import Quickshell
import Quickshell.Io
import "NetActions.js" as NA

// NetVpn — NetworkService's VPN up/down (nmcli via NetActions); state (vpns, vpnBusyName, errors) stays on svc.
Scope {
    id: vpn
    required property var svc
    function toggle(name, currentlyActive, uuid) {
        if ((!name && !uuid) || vpnProc.running) return
        svc.lastError = ""; svc.vpnActionError = ""; svc.vpnBusyName = name
        vpnProc.command = NA.vpn(name, currentlyActive, uuid)
        vpnProc.running = true
    }
    Process {
        id: vpnProc
        property string _errOut: ""
        stderr: StdioCollector { onStreamFinished: vpnProc._errOut = text.trim() }
        onExited: (code) => {
            const target = vpn.svc.vpnBusyName
            vpn.svc.vpnBusyName = ""
            if (code !== 0) vpn.svc.lastError = vpnProc._errOut || ("VPN error: " + target)
            vpn.svc.vpnActionError = code === 0 ? "" : qsTr("VPN change failed for %1. Try again.").arg(target)
            vpnProc._errOut = ""
            vpn.svc._refreshSaved()
            vpn.svc._pollNetwork()
        }
    }
}
