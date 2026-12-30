pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.wallpaper

// WallSheet — the wallpaper, or what the shell draws in its place, standing still.
Item {
    id: root
    readonly property string drawn: (ShellState.layout || {}).wallProcedural || ""
    clip: true
    Rectangle { anchors.fill: parent; color: Theme.surface; antialiasing: true }
    Image {
        anchors.fill: parent
        visible: root.drawn === ""
        source: {
            const p = WallpaperService.current
            return !p ? "" : p.startsWith("file://") ? p : "file://" + p.split("/").map(encodeURIComponent).join("/")
        }
        sourceSize: Qt.size(Math.min(1920, Math.round(root.width)), 0)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true; antialiasing: true; mipmap: true
        Accessible.ignored: true
    }
    Loader {
        anchors.fill: parent
        active: root.drawn !== ""
        sourceComponent: ProceduralWallpaperContent { choice: root.drawn; params: ShellState.layout.wallProceduralParams ?? null; active: true; idle: true; tag: "settings" }
    }
}
