pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// lifted from HudFramesLayer.qml (was inline component MicroGauge)
Rectangle {
    id: mg
    property real value: 0
    property color fillColor: Theme.signal
    width: 18; height: 2
    color: Theme.elevated
    Rectangle {
        width: Math.round(Math.max(0, Math.min(mg.width, mg.width * Math.max(0, Math.min(1, mg.value)))))
        height: parent.height
        color: mg.fillColor
    }
}
