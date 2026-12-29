import QtQuick
import qs.services

// SongTitle — the song, and who made it. A long title gets smaller and takes two lines. An action MPD refused says so here.
Item {
    id: t
    required property var host
    readonly property var p: host.player
    readonly property string by: [p.artist, p.album !== p.artist && p.album !== p.title ? p.album : ""].filter(x => x).join(", ")
    height: 146 * host.k
    Text {
        id: name
        width: parent.width; height: 92 * t.host.k
        verticalAlignment: Text.AlignBottom
        text: t.p.title
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
        fontSizeMode: Text.Fit
        minimumPixelSize: Math.round(t.host.tTitle * 0.42)
        lineHeight: 0.96
        color: t.host.ink
        font { family: Theme.fontDisplay; pixelSize: t.host.tTitle; weight: Font.Light; letterSpacing: -t.host.tTitle * 0.035 }
    }
    Text {
        anchors { top: name.bottom; topMargin: 10 * t.host.k; left: parent.left; right: parent.right }
        text: t.host.actionError ? qsTr("[!] MPD couldn't do that") : t.by
        Accessible.description: t.host.actionError
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: t.host.actionError ? Theme.warning : t.host.soft
        font { family: Theme.font; pixelSize: t.host.tSub }
    }
}
