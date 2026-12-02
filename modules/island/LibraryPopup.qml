pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// LibraryPopup — standalone IslandPopup wrapper (side rails / corner dock) around LibraryBody.
IslandPopup {
    id: pop
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    LibraryBody {
        id: body
        Layout.fillWidth: true
        cockpit: pop.cockpit
        active: pop.visible
    }
}
