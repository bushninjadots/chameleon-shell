import QtQuick
import qs.services

// StudioThumb — a small crop of one Studio image: the wallpaper switcher's ready thumbnail when there is one, else the file.
Image {
    id: root
    required property var entry
    property bool useOriginal: false
    readonly property bool useThumb: !useOriginal && Boolean(entry.thumb)
    onEntryChanged: useOriginal = false
    source: useThumb ? String(entry.thumb) : WallpaperStudioService.imageUrl(entry.path)
    sourceSize.width: useThumb ? 0 : 300
    fillMode: Image.PreserveAspectCrop
    autoTransform: true                      // photos the camera stored on their side
    asynchronous: true
    clip: true
    onStatusChanged: if (status === Image.Error && useThumb) useOriginal = true
}
