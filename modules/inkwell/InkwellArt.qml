import QtQuick
import qs.services

// InkwellArt — the album cover as a plain picture, or the "no cover" drawing (InkwellPlain, without a graphics card).
Item {
    id: art
    required property var ink
    InkwellNoCover { anchors.fill: parent; visible: !art.ink.hasCover; note: MprisService.hasPlayer }
    Image {
        anchors.fill: parent
        visible: art.ink.hasCover
        source: art.ink.shownArt
        sourceSize: Qt.size(512, 512)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
}
