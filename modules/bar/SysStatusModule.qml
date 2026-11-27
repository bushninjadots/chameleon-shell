import QtQuick
import qs.services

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
        text: root.hot ? "[!] SYS.STATUS // LOAD" : "SYS.STATUS // NOMINAL"
        ignoreTextOverride: root.hot
        baseColor: root.hot ? Theme.warning : (root.accentName ? root.accentColor : Theme.nominal)
        font.pixelSize: Theme.sizeSm
        strong: true
    }
}
