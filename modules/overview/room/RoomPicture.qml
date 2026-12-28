pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.components

// RoomPicture — what one window shows, for RoomWindow's shader: its live content, or its icon on a plain sheet until (or
// unless) Hyprland gives one. `live` follows the window; otherwise it is one picture, taken again when you turn to it.
Item {
    id: root
    property string addr: ""
    property string cls: ""
    property bool shown: false
    property bool live: false
    readonly property bool hasContent: Boolean(view.item && view.item.hasContent)
    // Hypr.clients addresses carry "0x"; HyprlandToplevel.address may not
    readonly property var toplevel: shown && addr ? Hyprland.toplevels.values.find(t => t.address === root.addr || "0x" + t.address === root.addr) || null : null
    readonly property var entry: AppCatalog.entryForClass(cls)

    Rectangle { anchors.fill: parent; color: Theme.elevated }
    AppIcon {
        anchors.centerIn: parent
        visible: !root.hasContent
        entry: root.entry
        appId: root.entry ? root.entry.id : root.cls
        size: Math.round(Math.max(24, Math.min(160, Math.min(root.width, root.height) * 0.28)))
        fallbackColor: Theme.muted
    }
    Loader {
        id: view
        anchors.fill: parent
        active: Boolean(root.toplevel && root.toplevel.wayland)
        sourceComponent: ScreencopyView {
            captureSource: root.toplevel ? root.toplevel.wayland : null
            live: root.live
            visible: hasContent
        }
    }
}
