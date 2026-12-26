import QtQuick
import Quickshell.Widgets
import qs.services

// WeekArtist — the picture of an artist in the Your week widget: the cover that played last, or their first letter.
ClippingRectangle {
    id: disc
    property var artist: null                    // { name, art } of WeekRules.total
    color: Theme.elevated
    Text {
        anchors.centerIn: parent
        visible: art.status !== Image.Ready
        textFormat: Text.PlainText
        text: (disc.artist?.name ?? "").charAt(0).toUpperCase()
        color: Theme.text
        font { family: Theme.fontDisplay; pixelSize: Math.max(Theme.sizeMd, Math.round(disc.height * 0.42)); weight: Font.Bold }
    }
    Image {
        id: art
        anchors.fill: parent
        source: disc.artist?.art ? MprisService.artworkUrl(disc.artist.art) : ""      // local files, or https while online lookups are on
        sourceSize: Qt.size(480, 480)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
    }
}
