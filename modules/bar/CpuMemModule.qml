import QtQuick
import qs.services

// "CPU 38% // MEM 62%" (same " // " separator as every other bar label)
Module {
    id: root
    Component.onCompleted: SystemStats.users++
    Component.onDestruction: SystemStats.users--
    implicitWidth: label.implicitWidth
    BarLabel {
        id: label
        anchors.verticalCenter: parent.verticalCenter
        text: "CPU " + Math.round(SystemStats.cpu * 100) + "% // MEM " + Math.round(SystemStats.mem * 100) + "%"
        font.pixelSize: Theme.sizeSm
        strong: true
    }
}
