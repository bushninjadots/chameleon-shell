pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// BatteryPopup — standalone IslandPopup wrapper (side rails / corner dock) around BatteryBody.
IslandPopup {
    id: root
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    BatteryBody {
        id: body
        cockpit: root.cockpit
        active: root.visible
        Layout.fillWidth: true
    }
}
