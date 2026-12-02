pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// NetPopup — standalone IslandPopup wrapper (side rails / corner dock) around NetBody.
IslandPopup {
    id: pop
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    NetBody {
        id: body
        Layout.fillWidth: true
        cockpit: pop.cockpit
        active: pop.visible
    }
}
