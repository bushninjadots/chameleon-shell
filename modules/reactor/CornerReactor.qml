import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.modules.reactor
import "ReactorGeom.js" as G

// CornerReactor — the Corner Reactor music dial (pen.dev sandbox reactor.js) on one screen: a Top-layer window in the
// corner from layout.reactor.corner that takes input only over the dial and, while unwound, the panel. It keeps clear
// of the bars through their exclusive zones (ExclusionMode.Normal, no zone of its own). Visual content: ReactorContent.
PanelWindow {
    id: win
    required property var modelData
    screen: win.modelData
    readonly property var side: G.corner((ShellState.layout.reactor || {}).corner)

    anchors {
        left: win.side.left
        right: !win.side.left
        top: win.side.top
        bottom: !win.side.top
    }
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.namespace: "chameleon-reactor"
    WlrLayershell.layer: WlrLayer.Bottom          // a desktop widget: windows cover it
    WlrLayershell.keyboardFocus: content.pinned ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region {
        item: content.dialHit
        shape: RegionShape.Ellipse
        Region { item: content.panelHit; intersection: Intersection.Combine }
    }

    // pin / unpin this screen's dial (a click on the dial, or `qs ipc call chameleon reactor` with the focused monitor)
    function toggle() { ReactorState.toggle(win.screen ? win.screen.name : "") }

    ReactorContent {
        id: content
        anchors.fill: parent
        active: win.visible
        screenName: win.screen ? win.screen.name : ""
        screenWidth: win.screen ? win.screen.width : 1920
    }
}
