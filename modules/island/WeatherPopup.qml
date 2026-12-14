pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// WeatherPopup — standalone IslandPopup wrapper (side rails / corner dock) around WeatherBody.
IslandPopup {
    id: root
    title: body.title
    meta: body.meta
    metaColor: body.metaColor
    panelW: body.panelW

    WeatherBody {
        id: body
        cockpit: root.cockpit
        active: root.visible
        Layout.fillWidth: true
    }
}
