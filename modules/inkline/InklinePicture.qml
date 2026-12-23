import QtQuick
import Quickshell.Widgets
import qs.services

// InklinePicture — one panel's picture in ink. The bar has two of them, so the old panel's ink can go home while the new
// one's comes. The album cover settles into the real, sharp picture; the drawings stay ink.
InklinePour {
    id: root
    property string kind: ""
    property bool wanted: false
    readonly property bool cover: root.kind === "player"
    readonly property bool hasCover: root.cover && art.status === Image.Ready
    gather: 0.25

    function open(k) { root.kind = k; root.wanted = true; root.pourIn(k === "player" ? 760 : 640) }
    function close(ms) { root.wanted = false; root.pourOut(ms) }
    inkOpacity: 1 - sharp.opacity

    InklineDrawing { anchors.fill: parent; kind: root.kind; active: root.wanted || !root.away; onChanged: root.refresh() }
    ClippingRectangle {
        anchors.fill: parent
        visible: root.cover
        radius: Theme.corner(10)
        color: root.hasCover ? "transparent" : Theme.elevated
        Image {
            id: art
            anchors.fill: parent
            source: root.cover ? MprisService.artUrl : ""
            sourceSize: Qt.size(320, 320)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true; smooth: true; mipmap: true
            onStatusChanged: if (status === Image.Ready) root.refresh()
        }
        Text {
            anchors.centerIn: parent
            visible: !root.hasCover
            text: "♪"
            color: Theme.prismPrimary
            font { family: Theme.font; pixelSize: Theme.sizeXl * 4 }
        }
    }
    ClippingRectangle {
        id: sharp
        parent: root                            // beside the ink's own copy, not in it
        x: root.box.x; y: root.box.y; width: root.box.width; height: root.box.height
        visible: opacity > 0 && !root.plain
        opacity: root.hasCover && root.settled && root.wanted ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(root.wanted ? 520 : 50) } }
        radius: Theme.corner(10)
        color: "transparent"
        Image { anchors.fill: parent; source: root.cover ? MprisService.artUrl : ""; sourceSize: Qt.size(320, 320); fillMode: Image.PreserveAspectCrop; asynchronous: true; smooth: true; mipmap: true }
    }
}
