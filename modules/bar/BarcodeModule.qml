import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// BarcodeModule — compact BarcodeStamp decal for bar sections or notch bays.
// Fit rules (the stamp is centred as one block, so a tall stamp drifts off the shared text line):
//   notch bay      → bars only, 8px tall (a 12px bay leaves 10px of room)
//   bar row        → bars + caption only when the bar is tall enough to hold the whole stamp with 4px to spare
//   icon density   → bars only, 10px
Module {
    id: root
    readonly property bool inBay: moduleKey.split(".")[1]?.indexOf("notch") === 0
    readonly property real room: bar ? bar.barH - 8 : 22
    readonly property bool caption: !inBay && density !== "icon" && room >= 26

    implicitWidth: stamp.implicitWidth
    implicitHeight: stamp.implicitHeight

    BarcodeStamp {
        id: stamp
        anchors.verticalCenter: parent.verticalCenter
        stampStyle: (ShellState.decals && ShellState.decals.stampStyle) || "code128"
        customLabel: (ShellState.decals && ShellState.decals.customLabel) || ""
        showLabel: root.caption
        barHeight: root.inBay ? 8 : root.density === "icon" ? 10 : 12
        accentColor: root.accentColor
        barColor: root.textRole ? Theme.namedColor(root.textRole, Theme.text) : Theme.text
        labelColor: root.textRole ? Theme.namedColor(root.textRole, Theme.muted) : Theme.muted
    }
}
