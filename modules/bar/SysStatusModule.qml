import QtQuick
import qs.services
import qs.components

// "SYS.STATUS // NOMINAL" — lime when healthy. (Turns amber with [!] if CPU is pegged.)
Module {
    id: root
    Component.onCompleted: SystemStats.users++
    Component.onDestruction: SystemStats.users--
    readonly property bool hot: SystemStats.cpu > 0.9
    implicitWidth: label.implicitWidth
    BarLabel {
        id: label
        anchors.verticalCenter: parent.verticalCenter
        text: status.shown   // decodes into place when the state flips (R1)
        ignoreTextOverride: root.hot
        baseColor: root.hot ? Theme.warning : (root.accentName ? root.accentColor : Theme.nominal)
        font.pixelSize: Theme.sizeSm
        strong: true
    }
    Decoder { id: status; target: root.hot ? "[!] SYS.STATUS // LOAD" : "SYS.STATUS // NOMINAL" }
}
