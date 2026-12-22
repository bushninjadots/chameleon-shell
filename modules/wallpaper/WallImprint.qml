pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs.services

// WallImprint — the Faultline skin's window imprints (pen.dev sandbox wallpaper.js trackImprints): one soft block per
// window on this screen's active workspace, drawn into an offscreen texture that wall-faultline.frag reads as
// "pressure" so the dot field sinks and bends under every window. Never visible itself. Holds Hypr's window list
// only while it exists (ProceduralWallpaper creates it for skin "faultline" + style "faultline" only).
Item {
    id: root
    property var screen: null
    readonly property var monitor: Hyprland.monitorFor(root.screen)
    readonly property int wsId: root.monitor?.activeWorkspace?.id ?? -1
    readonly property real ox: root.screen ? root.screen.x : 0
    readonly property real oy: root.screen ? root.screen.y : 0
    readonly property var windows: (Hypr.clients || []).filter(c => c && c.mapped !== false && c.hidden !== true
                                        && c.workspace && c.workspace.id === root.wsId && Array.isArray(c.at) && Array.isArray(c.size))

    Component.onCompleted: { Hypr.windowUsers += 1; Hypr.refreshWindows() }
    Component.onDestruction: Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1)
    onWsIdChanged: Hypr.refreshWindows()

    Repeater {
        model: root.windows
        Rectangle {
            required property var modelData
            x: modelData.at[0] - root.ox
            y: modelData.at[1] - root.oy
            width: modelData.size[0]
            height: modelData.size[1]
            radius: Theme.corner(24)
            color: Theme.text            // only the alpha channel is read
            opacity: 0.9
        }
    }
}
