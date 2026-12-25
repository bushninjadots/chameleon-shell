pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// RecordPopup — standalone IslandPopup wrapper (side rails / corner dock) around RecordBody.
IslandPopup {
    id: root
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    RecordBody {
        id: body
        cockpit: root.cockpit
        active: root.visible
        closer: root
        Layout.fillWidth: true
    }
}
