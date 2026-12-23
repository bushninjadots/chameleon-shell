import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// InkwellWindow — Inkwell, the music player, on one screen. The window always has room for the open player (resizing a layer
// surface while it moves makes it jump) and takes input only where something is drawn. Closed it lies under other windows
// like a desktop widget; open it comes above them and can take the keyboard. It keeps clear of the bars through their
// exclusive zones and claims none of its own.
PanelWindow {
    id: win
    required property var modelData
    screen: win.modelData
    anchors {
        left: player.spot.left
        right: player.spot.right
        top: player.spot.top
        bottom: !player.spot.top
    }
    implicitWidth: player.implicitWidth
    implicitHeight: player.implicitHeight
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.namespace: "chameleon-inkwell"
    WlrLayershell.layer: player.raised ? WlrLayer.Top : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: player.pinned ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region {
        item: player.shown ? player.dialHit : null
        shape: RegionShape.Ellipse
        Region { item: player.shown ? player.neckHit : null; intersection: Intersection.Combine }
        Region { item: player.shown ? player.footHit : null; intersection: Intersection.Combine }
        Region { item: player.panelHit.visible ? player.panelHit : null; intersection: Intersection.Combine }
    }
    InkwellPlayer {
        id: player
        anchors.fill: parent
        active: win.visible
        screenName: win.screen ? win.screen.name : ""
        screenWidth: win.screen ? win.screen.width : 1920
        screenHeight: win.screen ? win.screen.height : 1080
    }
}
