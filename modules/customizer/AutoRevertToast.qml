import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// AutoRevertToast — the 10 s "Keep this change?" strip shown after a risky SYS.CFG change.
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
            CustomizerLabel { text: qsTr("Keep this change? It goes back in %1 s").arg(win.countdown); font.letterSpacing: 0; font.pixelSize: Theme.sizeRead }
            StatusMorph { text: win.riskText; color: Theme.muted; font.pixelSize: Theme.sizeText; font.weight: Font.Medium; width: implicitWidth }   // R5: the change swaps in place
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 6
            CustomizerChoice { width: 104; height: 24; text: qsTr("Keep changes"); active: true; onPicked: win.keep() }
            CustomizerChoice { width: 60; height: 24; text: qsTr("Go back"); onPicked: win.revert() }
        }
    }
}
