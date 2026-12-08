pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// WallpaperTex — offscreen cached FBO texture provider of the current desktop wallpaper
// for shaders that draw live background pigments into living-ink particles and rings.
Item {
    id: root

    property string wallpaperPath: WallpaperService.current
    property bool _useRaw: false
    onWallpaperPathChanged: _useRaw = false
    Connections {
        target: WallpaperService
        function onThumbsRevChanged() { if (root._useRaw) root._useRaw = false }
    }
    readonly property string effectiveSource: {
        const thumb = !root._useRaw ? WallpaperService.thumbFor(wallpaperPath) : ""
        const s = thumb || wallpaperPath
        if (!s) return ""
        if (s.indexOf("file://") === 0) return s
        const h = new RegExp(String.fromCharCode(35), "g")
        return "file://" + s.replace(/%/g, "%25").replace(h, "%23").replace(/\?/g, "%3F")
    }
    readonly property bool ready: img.status === Image.Ready

    width: 320; height: 180
    visible: false
    layer.enabled: true
    layer.smooth: true
    Accessible.ignored: true

    Rectangle { anchors.fill: parent; color: Theme.base }

    Image {
        id: img
        anchors.fill: parent
        source: root.effectiveSource
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: true
        sourceSize: Qt.size(320, 180)
        onStatusChanged: if (status === Image.Error && !root._useRaw && root.wallpaperPath) root._useRaw = true
    }
}
