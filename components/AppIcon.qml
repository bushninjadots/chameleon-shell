import QtQuick
import Quickshell.Widgets
import qs.services
import qs.components

// AppIcon — one application icon with the shared fallback. Pass a known `entry` (cheap) or an `appId`;
// the fallback is the same `apps` line glyph the rest of the shell uses for unknown icons.
Item {
    id: root
    property string appId: ""
    property var entry: null
    property int size: 16
    property color fallbackColor: Theme.textSecondary

    readonly property var resolved: root.entry || AppCatalog.entryFor(root.appId)
    readonly property string source: AppCatalog.iconForEntry(root.resolved)
    implicitWidth: root.size
    implicitHeight: root.size

    IconImage {
        id: img
        anchors.fill: parent
        source: root.source
        visible: root.source !== "" && status !== Image.Error
        asynchronous: true
    }
    LineIcon {
        anchors.centerIn: parent
        visible: root.source === "" || img.status === Image.Error
        name: "apps"
        width: Math.round(root.size * 0.85)
        height: Math.round(root.size * 0.85)
        color: root.fallbackColor
    }
}
