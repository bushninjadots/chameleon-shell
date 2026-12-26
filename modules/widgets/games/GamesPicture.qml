import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.services
import qs.components
import "../../../components/FileUrl.js" as FileUrl

// GamesPicture — a game's upright cover, or its wide picture. Without a cover: a plate with its name. Without a wide
// picture: a screenshot, or the cover's colours far out of focus. The last picture stays until the new one is there.
ClippingRectangle {
    id: pic
    property var game: null
    property bool wide: false
    readonly property string cover: game?.cover ?? ""
    readonly property string broad: game ? game.hero || (game.shots || [])[0] || "" : ""
    readonly property bool washed: wide && broad === "" && cover !== ""
    readonly property bool loading: art.status === Image.Loading || wash.status === Image.Loading
    readonly property bool bare: wide ? broad === "" && cover === "" : art.status !== Image.Ready && art.status !== Image.Loading
    radius: Theme.corner(6)
    color: Theme.elevated

    Image {
        id: art
        anchors.fill: parent
        source: pic.washed ? "" : FileUrl.of(pic.wide ? pic.broad : pic.cover)
        sourceSize: pic.wide ? Qt.size(1440, 0) : Qt.size(480, 720)      // one size everywhere: the picture is read once
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
    }
    Image {
        id: wash
        anchors.fill: parent
        visible: false
        source: pic.washed ? FileUrl.of(pic.cover) : ""
        sourceSize.width: 360
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    MultiEffect { anchors.fill: wash; source: wash; visible: pic.washed && wash.status === Image.Ready; blurEnabled: true; blur: 1; blurMax: 64; autoPaddingEnabled: false }
    Item {
        anchors { fill: parent; margins: Math.round(Math.min(12, parent.width * 0.06)) }
        visible: pic.bare
        LineIcon { width: Math.round(Math.max(13, Math.min(28, pic.width * 0.18))); height: width; name: "gamepad"; color: Theme.textSecondary }
        Text {
            visible: !pic.wide && pic.width >= 36
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            textFormat: Text.PlainText
            text: pic.game?.name ?? ""
            wrapMode: Text.Wrap; elide: Text.ElideRight; maximumLineCount: 4
            color: Theme.text
            font { family: Theme.font; pixelSize: pic.width > 120 ? Theme.sizeLg : Theme.sizeXs; weight: Font.Bold }
        }
    }
}
