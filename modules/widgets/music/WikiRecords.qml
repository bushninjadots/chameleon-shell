pragma ComponentBehavior: Bound
import QtQuick

// WikiRecords — every record of the artist, the newest first.
GridView {
    id: view
    required property var host                   // WikiWidget
    readonly property var list: host.records.map((r, i) => ({ r: r, i: i })).reverse()
    readonly property int across: Math.max(2, Math.floor((width - 8) / Math.max(118, host.plan.meta * 9.5)))
    cellWidth: Math.floor((width - 6) / across); cellHeight: cellWidth - 14 + host.plan.line * 3 + 20
    model: list
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: !host.still
    Connections { target: view.host; function onArtistChanged() { view.positionViewAtBeginning() } }
    delegate: WikiRecord {
        required property var modelData
        host: view.host
        record: modelData.r
        now: modelData.i === view.host.record
        side: view.cellWidth - 14
        width: side
    }
    WikiThumb { view: view }
}
