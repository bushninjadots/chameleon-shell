pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// TimePopup — standalone IslandPopup wrapper (side rails / corner dock) around TimeBody.
IslandPopup {
    id: pop
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    TimeBody {
        id: body
        Layout.fillWidth: true
        cockpit: pop.cockpit
        active: pop.visible
    }
}
