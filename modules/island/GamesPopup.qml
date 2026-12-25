pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.games

// GamesPopup — standalone IslandPopup wrapper (side rails / corner dock) around GamesBody.
IslandPopup {
    id: root
    panelW: body.panelW

    GamesBody {
        id: body
        screenW: root.bar && root.bar.screen ? root.bar.screen.width : 1920
        maxH: root.maxBodyH
        cockpit: root.cockpit
        active: root.visible
        onDone: root.close()
        Layout.fillWidth: true
    }
}
