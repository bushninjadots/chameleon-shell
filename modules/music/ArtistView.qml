import QtQuick
import QtQuick.Layouts
import qs.services
import Quickshell.Widgets
import qs.components

// ArtistView — Inkform Music's Artist tab (HANDOVER §3.4 "Artist"): round portrait with a double ring, name,
// MusicBrainz facts, stats (releases, tracks in your library, liked), the Wikipedia bio, then the discography as
// round covers that turn on hover. Albums in your library play on click (the queue becomes the album); the rest are
// dimmed. Online data comes from ArtistService (MusicBrainz + Wikipedia); library data from MPD.
Item {
    id: av
    required property var host
    readonly property var mpd: host.mpd
    readonly property string name: (host.player.artist || "").split(/\s*[,;&]\s*|\s+feat\.?\s+/i)[0]
    readonly property var info: ArtistService.get(name)
    readonly property bool found: !!info && !info.none
    property var local: null            // { tracks, liked, albums: [{ album, count, date, files }] }
    property string _for: ""

    function norm(s) { return String(s || "").toLowerCase().replace(/[([].*?[)\]]/g, "").replace(/[^a-z0-9]+/g, "") }
    function localFor(title) { const k = norm(title); return local ? local.albums.find(a => norm(a.album) === k) || null : null }
    readonly property var extraLocal: !local ? [] : local.albums.filter(a => !found || !info.albums.some(o => norm(o.title) === norm(a.album)))
    function play(al) { if (al && al.files.length) { mpd.replaceWith(al.files, 0); host.setTab(1) } }
    function load() {
        if (!visible || !name) return
        ArtistService.request(name)
        if (host.mpdReady && _for !== name) { _for = name; local = null; mpd.artist(name, r => { if (av._for === av.name) av.local = r }) }
    }
    onNameChanged: load()
    onVisibleChanged: load()
    Connections { target: ArtistService; function onOnlineChanged() { av.load() } }
    Connections { target: av.host; function onMpdReadyChanged() { av.load() } }

    ViewHeader { id: hdr; width: parent.width; host: av.host; label: qsTr("Artist"); meta: av.found ? qsTr("MusicBrainz · Wikipedia") : "" }
    Text {
        visible: !av.found
        anchors { top: hdr.bottom; topMargin: 40; left: parent.left; right: parent.right }
        wrapMode: Text.Wrap
        text: !av.name ? qsTr("This track has no artist tag.")
            : ArtistService.loading === av.name ? qsTr("Looking up %1…").arg(av.name)
            : ArtistService.failed === av.name ? qsTr("[!] Couldn't reach MusicBrainz. Try again later.")
            : av.info && av.info.none ? qsTr("No MusicBrainz entry for %1.").arg(av.name)
            : !ArtistService.online ? qsTr("Online music lookups are turned off in Privacy.") : ""
        color: ArtistService.failed === av.name ? Theme.warning : Theme.textSecondary
        font { family: Theme.font; pixelSize: av.host.tRow }
    }

    Flickable {
        id: fl
        visible: av.found
        anchors { left: parent.left; right: parent.right; top: hdr.bottom; topMargin: 16; bottom: parent.bottom }
        contentHeight: col.height + 80
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: fl.width
            spacing: 12
            RowLayout {
                width: col.width
                spacing: 20
                Item {
                    Layout.preferredWidth: 130; Layout.preferredHeight: 130
                    Rectangle { anchors.fill: parent; radius: width / 2; color: "transparent"; border.width: 1; border.color: Theme.hairline }
                    ClippingRectangle {
                        anchors.centerIn: parent; width: 118; height: 118; radius: 59
                        color: Theme.surface
                        border.width: 2; border.color: Theme.prismPrimary
                        LineIcon { anchors.centerIn: parent; visible: portrait.status !== Image.Ready; width: 24; height: 24; name: "note"; color: Theme.muted }
                        Image { id: portrait; anchors { fill: parent; margins: 3 } source: !av.found || !av.info.image ? "" : av.info.image.charAt(0) === "/" ? "file://" + av.info.image : av.info.image; sourceSize: Qt.size(236, 236); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text { Layout.fillWidth: true; text: av.found ? av.info.name : ""; textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; color: Theme.text; font { family: Theme.fontDisplay; pixelSize: av.host.tSub; weight: Font.DemiBold } }
                    Text {
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        text: !av.found ? "" : [av.info.type, av.info.country, av.info.begin ? av.info.begin.slice(0, 4) + "–" + (av.info.end ? av.info.end.slice(0, 4) : "") : ""].filter(x => x).join("  ·  ")
                        color: Theme.textSecondary; elide: Text.ElideRight
                        font { family: Theme.font; pixelSize: av.host.tMeta }
                    }
                    Text { Layout.fillWidth: true; visible: text !== ""; textFormat: Text.PlainText; text: av.found ? av.info.tags.join(", ") : ""; color: Theme.textSecondary; elide: Text.ElideRight; font { family: Theme.font; pixelSize: av.host.tMeta } }
                    Row {
                        Layout.topMargin: 8
                        spacing: 24
                        Repeater {
                            model: [
                                { n: av.found ? av.info.albums.length : 0, l: qsTr("Releases") },
                                { n: av.local ? av.local.tracks : 0, l: qsTr("In library") },
                                { n: av.local ? av.local.liked : 0, l: qsTr("Liked") }
                            ]
                            Column {
                                required property var modelData
                                Text { text: modelData.n; color: Theme.text; font { family: Theme.fontMono; pixelSize: av.host.tRow; weight: Font.DemiBold; features: { "tnum": 1 } } }
                                Text { text: modelData.l.toUpperCase(); color: Theme.textSecondary; font { family: Theme.fontMono; pixelSize: av.host.tLabel; letterSpacing: 1.2 } }
                            }
                        }
                    }
                }
            }
            Text {
                id: bio
                property bool open: false
                visible: text !== ""
                width: Math.min(col.width, av.host.tRow * 0.62 * 52)        // about 52 characters wide
                text: av.found ? av.info.bio : ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: open ? 40 : 5
                elide: Text.ElideRight
                lineHeight: 1.25
                color: Theme.textSecondary
                font { family: Theme.font; pixelSize: av.host.tMeta }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bio.open = !bio.open }
                Accessible.role: Accessible.Button
                Accessible.name: bio.open ? qsTr("Collapse biography") : qsTr("Expand biography")
            }
            ViewHeader { width: col.width; topPadding: 10; host: av.host; label: qsTr("Discography"); meta: !av.found ? "" : qsTr("%1 of %2 in your library · dimmed = not owned").arg(av.info.albums.filter(o => !!av.localFor(o.title)).length).arg(av.info.albums.length) }
            Flow {
                id: grid
                width: col.width
                spacing: 16
                Repeater {
                    model: av.found ? av.info.albums : []
                    AlbumDisc {
                        required property var modelData
                        width: (grid.width - 32) / 3
                        host: av.host
                        title: modelData.title
                        sub: modelData.year + (modelData.type && modelData.type !== "Album" ? "  ·  " + modelData.type : "")
                        cover: modelData.cover ? (modelData.cover.charAt(0) === "/" ? "file://" + modelData.cover : modelData.cover) : CoverService.url(av.name, modelData.title)
                        mine: av.localFor(modelData.title)
                        playing: av.norm(modelData.title) === av.norm(av.host.player.album)
                        onPicked: av.play(mine)
                    }
                }
                Repeater {
                    model: av.extraLocal
                    AlbumDisc {
                        required property var modelData
                        width: (grid.width - 32) / 3
                        host: av.host
                        title: modelData.album || qsTr("Untagged tracks")
                        sub: [modelData.date, qsTr("%1 tracks").arg(modelData.count)].filter(x => x).join("  ·  ")
                        cover: av.mpd.artUrl(modelData.first) || CoverService.url(av.name, modelData.album)
                        mine: modelData
                        playing: av.norm(modelData.album) === av.norm(av.host.player.album)
                        onPicked: av.play(mine)
                    }
                }
            }
        }
    }
}
