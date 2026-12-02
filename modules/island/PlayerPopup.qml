pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// PlayerPopup — standalone IslandPopup wrapper (side rails / corner dock) around PlayerBody.
IslandPopup {
    id: root
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    PlayerBody {
        id: body
        cockpit: root.cockpit
        active: root.visible
        moduleKey: root.module ? root.module.moduleKey : ""
        Layout.fillWidth: true
    }
}
