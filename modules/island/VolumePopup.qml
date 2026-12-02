pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// VolumePopup — standalone IslandPopup wrapper (side rails / corner dock) around VolumeBody.
IslandPopup {
    id: pop
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    VolumeBody {
        id: body
        Layout.fillWidth: true
        cockpit: pop.cockpit
        active: pop.visible
    }
}
