// SealMusic — the song that is playing, with its three buttons. Straight from MPRIS, and gone when nothing has a player.
import QtQuick
import Quickshell.Services.Mpris

Row {
    id: root
    required property var look
    required property int size
    readonly property var players: Mpris.players.values
    readonly property var player: players.find(p => p.isPlaying) || players.find(p => p.trackTitle !== "") || null
    visible: player !== null
    spacing: 4

    component Key: Item {
        id: key
        property string glyph: ""
        property string label: ""
        property bool can: true
        signal pressed()
        width: root.size * 2.9; height: width
        opacity: can ? 1 : 0.4
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: if (can) pressed()
        Rectangle { anchors.fill: parent; radius: 8; color: root.look.cElev; visible: area.containsMouse && key.can }
        Canvas {      // three small signs, drawn once
            anchors.centerIn: parent; width: 16; height: 16; scale: root.size / 14
            property color ink: root.look.cText
            property string glyph: key.glyph
            onInkChanged: requestPaint()
            onGlyphChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"), tri = (a, b) => { c.beginPath(); c.moveTo(a, 2); c.lineTo(a, 14); c.lineTo(b, 8); c.fill() }
                c.clearRect(0, 0, width, height); c.fillStyle = ink
                if (glyph === "play") tri(4, 14)
                else if (glyph === "pause") { c.fillRect(3, 2, 3.5, 12); c.fillRect(9.5, 2, 3.5, 12) }
                else if (glyph === "next") { tri(2, 11); c.fillRect(11.5, 2, 2.5, 12) }
                else { tri(14, 5); c.fillRect(2, 2, 2.5, 12) }
            }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (key.can) key.pressed() }
    }
    Key { glyph: "back"; label: "Previous song"; can: root.player !== null && root.player.canGoPrevious; onPressed: root.player.previous() }
    Key { glyph: root.player !== null && root.player.isPlaying ? "pause" : "play"; label: glyph === "pause" ? "Pause" : "Play"
          can: root.player !== null && root.player.canTogglePlaying; onPressed: root.player.togglePlaying() }
    Key { glyph: "next"; label: "Next song"; can: root.player !== null && root.player.canGoNext; onPressed: root.player.next() }
    Column {
        anchors.verticalCenter: parent.verticalCenter
        leftPadding: 8
        width: Math.min(26 * root.size, implicitWidth)
        Line { text: root.player !== null ? root.player.trackTitle : "" }
        Line { text: root.player !== null ? root.player.trackArtist : ""; color: root.look.cTextSecondary }
    }
    component Line: Text {
        textFormat: Text.PlainText; color: root.look.cText
        width: Math.min(25 * root.size, implicitWidth); elide: Text.ElideRight
        font { family: root.look.font; pixelSize: root.size; weight: Font.Medium }
    }
}
