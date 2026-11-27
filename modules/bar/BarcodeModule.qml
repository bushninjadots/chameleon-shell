import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// BarcodeModule — tactical BarcodeStamp decal for bar sections or notch tabs.
Module {
    id: root

    implicitWidth: stamp.implicitWidth

    BarcodeStamp {
        id: stamp
        anchors.verticalCenter: parent.verticalCenter
        showLabel: root.density !== "icon"
        barHeight: root.density === "icon" ? 14 : 15
    }
}
