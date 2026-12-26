import QtQuick
import qs.services
import "../../../components/FileUrl.js" as FileUrl
import "../games"

// WikiRecord — one record of an artist: cover, title, year. The one the song is from is marked. `line`: on the shelf,
// where the year stands on a line under the cover.
Item {
    id: rec
    required property var host                   // WikiWidget
    required property var record                 // { title, year, type, cover }
    property bool now: false
    property bool line: false
    property int side: 100
    readonly property color mark: now ? host.accentPrimary : host.words
    implicitHeight: cover.height + words.height + (line ? 14 : 6)
    InkPictureFace {
        id: cover
        width: rec.side; height: rec.side; radius: Theme.corner(6)
        name: rec.record.title
        source: rec.record.cover ? FileUrl.of(rec.record.cover) : ""
    }
    Rectangle { visible: rec.line; y: rec.side + 8; width: rec.width; height: 2; color: rec.mark; opacity: rec.now ? 1 : 0.4 }
    Column {
        id: words
        y: rec.side + (rec.line ? 14 : 6); width: rec.side
        GamesLabel { visible: rec.line; host: rec.host; width: parent.width; maximumLineCount: 1; text: rec.record.year || "?"; color: rec.mark; font { pixelSize: rec.host.plan.meta; weight: Font.Bold } }
        GamesLabel { host: rec.host; width: parent.width; maximumLineCount: rec.line ? 2 : 1; text: rec.record.title; font { pixelSize: rec.host.plan.meta; weight: rec.line ? Font.Medium : Font.Bold } }
        GamesLabel { visible: !rec.line; host: rec.host; width: parent.width; maximumLineCount: 1; text: [rec.record.year, rec.record.type === "EP" ? "EP" : ""].filter(Boolean).join(", "); font.pixelSize: rec.host.plan.meta }
        GamesLabel { visible: !rec.line && rec.now; host: rec.host; width: parent.width; maximumLineCount: 1; text: rec.host.heardNow ? qsTr("Playing now") : qsTr("Last played"); color: rec.mark; font { pixelSize: rec.host.plan.meta; weight: Font.Bold } }
    }
    Accessible.role: Accessible.ListItem
    Accessible.name: [record.title, record.year, now ? qsTr("playing now") : ""].filter(Boolean).join(", ")
}
