pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// PlayerPopup — standalone IslandPopup wrapper (side rails / corner dock) around PlayerBody.
IslandPopup {
    id: pop
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    PlayerBody {
        id: body
        Layout.fillWidth: true
        cockpit: pop.cockpit
        active: pop.visible
        moduleKey: pop.module ? pop.module.moduleKey : ""
    }
}
