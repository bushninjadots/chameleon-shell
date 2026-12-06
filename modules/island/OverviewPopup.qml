pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// OverviewPopup — standalone IslandPopup wrapper (side rails / corner dock) around OverviewBody.
IslandPopup {
    id: root
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    OverviewBody {
        id: body
        cockpit: root.cockpit
        active: root.visible
        keyboardOpened: root.keyboardOpened
        module: root.module
        bar: root.bar
        maxBodyH: root.maxBodyH
        Layout.fillWidth: true
    }
}
