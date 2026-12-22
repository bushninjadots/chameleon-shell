import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// AutoRevertToast — the 10 s "LAYOUT UPDATED // AUTO-REVERT" strip shown after a risky SYS.CFG change.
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
    // Take the keyboard only while the strip is up: Tab reaches KEEP CHANGES / REVERT, Escape reverts.
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    Rectangle {
        radius: Theme.corner(8)
        anchors.fill: parent
        focus: win.visible
        Keys.onEscapePressed: win.revert()
        Keys.onReturnPressed: win.keep()
        Keys.onEnterPressed: win.keep()
        color: Theme.base
        border.width: 1
        border.color: Theme.signal
        Column {
            x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 1
            CustomizerLabel { text: "[LAYOUT UPDATED // AUTO-REVERT IN " + String(win.countdown).padStart(2, "0") + "s]"; font.pixelSize: Theme.sizeSm }
            StatusMorph { text: win.riskText; color: Theme.muted; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium; width: implicitWidth }   // R5: the change swaps in place
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 6
            CustomizerChoice { width: 104; height: 24; text: "KEEP CHANGES"; active: true; onPicked: win.keep() }
            CustomizerChoice { width: 60; height: 24; text: "REVERT"; onPicked: win.revert() }
        }
    }
}
