import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// MemMeterModule — compact "MEM" label, 12-segment decor meter, and live % inside BarWell.
Module {
    id: root
    implicitWidth: well.implicitWidth
    implicitHeight: 24
    Component.onCompleted: SystemStats.users++
    Component.onDestruction: SystemStats.users--

    BarWell {
        id: well
        mod: root
        fault: SystemStats.mem > 0.92

        Row {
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
                width: 68
                height: 10
                padding: 2
                gap: 1
                segments: 12
                variant: "decor"
                activeColor: root.accentName ? root.accentColor : Theme.decor
                value: SystemStats.mem
                anchors.verticalCenter: parent.verticalCenter
            }
            BarLabel {
                visible: root.density !== "icon" && !root.compactPressure
                text: Math.round(SystemStats.mem * 100) + "%"
                baseColor: SystemStats.mem > 0.92 ? Theme.warning : Theme.text
                font.pixelSize: Theme.sizeSm
                strong: true
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
