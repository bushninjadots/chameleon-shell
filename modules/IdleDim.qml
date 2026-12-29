import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// IdleDim — a dark layer over every screen, the warning before the lock on a computer whose screen has no backlight to turn
// down. tools/idle-do.sh asks for it over IPC (`idle dim true|false`, EssentialsHost). It also goes at the first input, so it
// can't stay when hypridle ends. Clicks go through it.
Scope {
    id: root
    signal done()
    IdleMonitor { timeout: 1; respectInhibitors: false; onIsIdleChanged: if (!isIdle) root.done() }
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region {}
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "chameleon-idle-dim"
            Rectangle {
                anchors.fill: parent
                color: "black"
                opacity: 0
                Component.onCompleted: opacity = 0.7
                Behavior on opacity { NumberAnimation { duration: Theme.animMs(600) } }
            }
        }
    }
}
