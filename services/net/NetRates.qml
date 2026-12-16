import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "NetParse.js" as NP

// NetRates — /proc/net/dev throughput for NetworkService (svc): read every second only while svc.rateUsers > 0.
Scope {
    id: rates
    required property var svc
    property var _lastNet: null
    readonly property bool wanted: svc.rateUsers > 0
    onWantedChanged: if (!wanted) { svc.rxRate = 0; svc.txRate = 0; rates._lastNet = null }   // no stale rates on reopen

    Timer {
        interval: Math.round(1000 * ContextProfile.pollScale)
        running: rates.wanted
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
            if (!rates.wanted) return
            const r = NP.rates(rates._lastNet, text(), Date.now())
            rates.svc.rxRate = r.rx; rates.svc.txRate = r.tx; rates._lastNet = r.last
        }
    }
}
