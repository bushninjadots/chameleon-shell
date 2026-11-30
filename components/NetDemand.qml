import QtQuick
import qs.services

// NetDemand — holds NetworkService demand while a consumer actually shows the data, like SystemStats.users:
//   rates: true → +1 NetworkService.rateUsers (1s /proc/net/dev throughput sampling)
//   scan:  true → +1 NetworkService.scanUsers (15s link-status + Bluetooth probes)
// Bind both to the consumer's visibility; the hold is released on change and on destruction.
QtObject {
    id: root
    property bool rates: false
    property bool scan: false
    property bool _r: false
    property bool _s: false
    function sync() {
        if (root.rates !== root._r) { NetworkService.rateUsers += root.rates ? 1 : -1; root._r = root.rates }
        if (root.scan !== root._s) { NetworkService.scanUsers += root.scan ? 1 : -1; root._s = root.scan }
    }
    onRatesChanged: root.sync()
    onScanChanged: root.sync()
    Component.onCompleted: root.sync()
    Component.onDestruction: {
        if (root._r) NetworkService.rateUsers -= 1
        if (root._s) NetworkService.scanUsers -= 1
        root._r = false; root._s = false
    }
}
