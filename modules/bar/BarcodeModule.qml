import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// BarcodeModule — compact BarcodeStamp decal for bar sections or notch tabs.
Module {
    id: root

    implicitWidth: stamp.implicitWidth

    BarcodeStamp {
        id: stamp
        anchors.verticalCenter: parent.verticalCenter
        stampStyle: (ShellState.decals && ShellState.decals.stampStyle) || "code128"
        customLabel: (ShellState.decals && ShellState.decals.customLabel) || ""
        showLabel: root.density !== "icon"
        barHeight: root.density === "icon" ? 10 : 12
        accentColor: root.accentColor
        barColor: root.textRole ? Theme.namedColor(root.textRole, Theme.text) : Theme.text
        labelColor: root.textRole ? Theme.namedColor(root.textRole, Theme.muted) : Theme.muted
    }
}
