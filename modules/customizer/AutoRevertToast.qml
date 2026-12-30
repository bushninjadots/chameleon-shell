import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// AutoRevertToast — the 10 s "Keep this change?" strip shown after a risky SYS.CFG change (AutoRevertStrip), on the real desktop.
// Settings taken apart covers the screen and shows the strip itself (ApartStage).
PanelWindow {
    id: win
    required property var targetScreen
    property int countdown: 0
    property string riskText: ""
    signal keep()
    signal revert()

    visible: win.countdown > 0
    screen: win.targetScreen
    anchors.bottom: true
    margins.bottom: ShellState.bottomBarReservedHeight + 40
    implicitWidth: 520
    implicitHeight: 38
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-toast"
    WlrLayershell.layer: WlrLayer.Overlay
    // Take the keyboard only while the strip is up: Tab reaches Keep changes / Go back, Escape reverts.
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    AutoRevertStrip {
        anchors.fill: parent
        focus: win.visible
        countdown: win.countdown
        riskText: win.riskText
        onKeep: win.keep()
        onRevert: win.revert()
    }
}
