pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// VolumePopup — standalone IslandPopup wrapper (side rails / corner dock) around VolumeBody.
IslandPopup {
    id: root
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    VolumeBody {
        id: body
        cockpit: root.cockpit
        active: root.visible
        Layout.fillWidth: true
    }
}
