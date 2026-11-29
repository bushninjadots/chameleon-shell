import QtQuick
import qs.services

// NetDemand — holds NetworkService demand while a consumer actually shows the data, like SystemStats.users:
//   rates: true → +1 NetworkService.rateUsers (1s /proc/net/dev throughput sampling)
//   scan:  true → +1 NetworkService.scanUsers (15s link-status + Bluetooth probes)
// Bind both to the consumer's visibility; the hold is released on change and on destruction.
QtObject {
    id: d
    property bool rates: false
    property bool scan: false
    property bool _r: false
    property bool _s: false
    function sync() {
        if (rates !== _r) { NetworkService.rateUsers += rates ? 1 : -1; _r = rates }
        if (scan !== _s) { NetworkService.scanUsers += scan ? 1 : -1; _s = scan }
    }
    onRatesChanged: sync()
    onScanChanged: sync()
    Component.onCompleted: sync()
    Component.onDestruction: {
        if (_r) NetworkService.rateUsers -= 1
        if (_s) NetworkService.scanUsers -= 1
        _r = false; _s = false
    }
}
