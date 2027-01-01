import QtQuick
import qs.services
import qs.components
import "StashPlacement.js" as Placement

// StashFace — the picture of one stashed thing: the image itself, or for anything else a card that says what it is (the first
// lines of a note, a link's site, a file's ending). Used by the Stash's tiles and by the ink that carries them (InkFlightItem).
// `painted` is the part of the item the picture covers.
Item {
    id: face
    property var entry: null                       // { kind, name, value, mime }
    property bool sharp: false                     // exact box, full resolution (the ink); else fitted into the item
    readonly property string kind: Placement.faceKind(face.entry)
    readonly property bool isImage: face.kind === "image" && img.status !== Image.Error
    readonly property size natural: face.isImage && img.status === Image.Ready ? Qt.size(img.implicitWidth, img.implicitHeight) : Qt.size(0, 0)
    readonly property bool ready: !face.entry ? false : !face.isImage || img.status === Image.Ready
    readonly property rect painted: face.isImage && img.status === Image.Ready && !face.sharp
        ? Qt.rect((width - img.paintedWidth) / 2, (height - img.paintedHeight) / 2, img.paintedWidth, img.paintedHeight)
        : Qt.rect(0, 0, width, height)

    Image {
        id: img
        anchors.fill: parent
        visible: face.isImage
        source: face.kind === "image" ? face.entry.value : ""
        // only one side is given, so the picture keeps its shape
        sourceSize.width: Math.min(2560, Math.max(64, Math.ceil(face.width * 2)))
        fillMode: face.sharp ? Image.Stretch : Image.PreserveAspectFit
        asynchronous: true
        cache: false
        mipmap: true
    }
    Rectangle {
        id: card
        anchors.fill: parent
        visible: !face.isImage
        radius: face.sharp ? 0 : Theme.corner(6)
        color: Theme.elevated
        readonly property bool wordy: face.kind === "text"
        LineIcon {
            visible: !card.wordy
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -8
            width: 14; height: 14
            scale: Math.max(0.5, Math.min(2, card.height / 40))
            name: face.kind === "link" ? "cloud" : face.kind === "audio" ? "note" : face.kind === "archive" ? "tray" : face.kind === "folder" ? "stash" : "book"
            color: Theme.text
        }
        Text {
            anchors { left: parent.left; right: parent.right; margins: 6 }
            anchors.top: card.wordy ? parent.top : undefined
            anchors.bottom: parent.bottom
            textFormat: Text.PlainText
            text: Placement.faceText(face.entry)
            color: card.wordy ? Theme.text : Theme.textSecondary
            horizontalAlignment: card.wordy ? Text.AlignLeft : Text.AlignHCenter
            wrapMode: card.wordy ? Text.Wrap : Text.NoWrap
            elide: Text.ElideRight
            maximumLineCount: card.wordy ? 4 : 1
            font.family: Theme.font; font.features: Theme.fontFeatures
            font.pixelSize: Theme.sizeRead
            font.weight: card.wordy ? Font.Normal : Font.Bold
        }
    }
}
