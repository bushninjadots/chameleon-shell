import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// CaffeineInhibitor — a 1 px layer surface holding the Wayland idle inhibitor, only while CaffeineService is on.
// Moved out of shell.qml (bootstrap ceiling); behaviour unchanged.
LazyLoader {
    active: CaffeineService.enabled
    PanelWindow {
        id: caffeineWin
        anchors { top: true; left: true }
        implicitWidth: 1; implicitHeight: 1
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "chameleon-caffeine"
        IdleInhibitor { window: caffeineWin; enabled: true }
    }
}
