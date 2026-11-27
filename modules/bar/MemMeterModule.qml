import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// MemMeterModule — compact "MEM" muted label + 16-segment signal meter.
Module {
    id: root

    Component.onCompleted: SystemStats.users++
    Component.onDestruction: SystemStats.users--

    implicitWidth: row.implicitWidth

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        BarLabel {
            visible: root.density !== "icon"
            text: "MEM"
            baseColor: Theme.muted
            font.pixelSize: Theme.sizeSm
            strong: true
            anchors.verticalCenter: parent.verticalCenter
        }

        SegmentedMeter {
            width: 92
            height: 10
            padding: 2
            gap: 1
            segments: 16
            variant: "signal"
            activeColor: root.accentName ? root.accentColor : Theme.signal
            value: SystemStats.mem
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
