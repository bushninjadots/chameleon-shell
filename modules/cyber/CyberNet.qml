import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import "CyberMath.js" as CM

// CyberNet — NET oscilloscope (sandbox .cb-net): combined rx+tx throughput over the last 38 samples (1 s each,
// NetworkService rates held through NetDemand while shown), scaled to the window's peak, plus the current rate.
Row {
    id: net
    property bool live: true                   // host: visible && active (data, not motion)
    property var hist: []
    property real peak: 32768
    spacing: 7
    readonly property color kInk: CM.mix(Theme.signal, Theme.muted, 0.3)

    NetDemand { rates: net.live }
    Connections {
        target: NetworkService
        enabled: net.live
        function onRxRateChanged() { net.sample() }
    }
    function sample() {
        const v = NetworkService.rxRate + NetworkService.txRate
        const raw = CM.pushHist(net._raw, v, 38)
        net._raw = raw
        net.peak = Math.max(32768, Math.max.apply(null, raw))
        net.hist = raw.map(x => x / net.peak)
    }
    property var _raw: []
    onLiveChanged: if (!live) { _raw = []; hist = [] }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: "NET"
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.letterSpacing: 1.4
        color: net.kInk
    }
    Item {
        width: 76; height: 22
        anchors.verticalCenter: parent.verticalCenter
        Repeater {   // grid
            model: 10
            Rectangle { required property int index; x: index * 8; width: 1; height: 22; color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.2) }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {   // halo
                strokeColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.3)
                strokeWidth: 3.5; fillColor: "transparent"
                PathSvg { path: CM.graphPath(net.hist, 76, 22, false) || "M0 20 H76" }
            }
            ShapePath {
                strokeColor: Theme.signal
                strokeWidth: 1.4; fillColor: "transparent"
                PathSvg { path: CM.graphPath(net.hist, 76, 22, false) || "M0 20 H76" }
            }
        }
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        width: 36
        text: CM.fmtRate(NetworkService.rxRate + NetworkService.txRate)
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm
        color: Theme.textSecondary
    }
}
