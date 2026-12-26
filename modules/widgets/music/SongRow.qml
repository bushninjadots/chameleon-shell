import QtQuick
import qs.services
import qs.components
import "../games"
import "../../../services/week/SongRules.js" as Songs

// SongRow — one song of the Your songs widget: its cover, title, artist and how often it was played. `low`: in the strip,
// where the number stands under the title.
Item {
    id: row
    required property var host                   // SongsWidget
    required property var song
    property bool low: false
    signal picked()
    readonly property var at: host.plan.rows
    readonly property int pic: low ? host.plan.items?.pic ?? 0 : at?.pic ?? 0
    readonly property int end: low ? width : at?.dots ? at.dots.x - 12 : width - (at?.count ?? 0) - 8      // the rings begin there
    Rectangle { visible: act.containsMouse; anchors { fill: parent; leftMargin: -6; rightMargin: -6; topMargin: row.low ? 0 : 1; bottomMargin: row.low ? 0 : 1 } radius: Theme.corner(8); color: row.host.words; opacity: 0.11 }
    InkPictureFace { id: art; anchors.verticalCenter: parent.verticalCenter; width: row.pic; height: row.pic; radius: Theme.corner(5); name: row.song.title; source: row.host.art(row.song) }
    Column {
        x: row.pic + 12; width: Math.max(0, row.end - x)
        anchors.verticalCenter: parent.verticalCenter
        GamesLabel { host: row.host; width: parent.width; maximumLineCount: 1; text: row.song.title; font { pixelSize: row.host.plan.meta; weight: Font.Bold } }
        GamesLabel { host: row.host; width: parent.width; maximumLineCount: 1; text: row.low ? Songs.plays(row.song.plays) : row.song.artist; font.pixelSize: row.host.plan.meta }
    }
    GamesLabel { visible: !row.low; host: row.host; anchors { right: parent.right; verticalCenter: parent.verticalCenter } wrapMode: Text.NoWrap; text: Songs.plays(row.song.plays); font { pixelSize: row.host.plan.meta; weight: Font.Bold } }
    PanelAction { id: act; anchors.fill: parent; enabled: !row.host.still; hoverEnabled: true; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; label: qsTr("%1 by %2, %3").arg(row.song.title).arg(row.song.artist).arg(Songs.plays(row.song.plays)); onActivated: row.picked() }
}
