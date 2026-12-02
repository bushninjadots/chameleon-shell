pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// TimePopup — standalone IslandPopup wrapper (side rails / corner dock) around TimeBody.
IslandPopup {
    id: root
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    TimeBody {
        id: body
        cockpit: root.cockpit
        active: root.visible
        Layout.fillWidth: true
    }
}
