pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// NetPopup — standalone IslandPopup wrapper (side rails / corner dock) around NetBody.
IslandPopup {
    id: root
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    NetBody {
        id: body
        cockpit: root.cockpit
        active: root.visible
        Layout.fillWidth: true
    }
}
