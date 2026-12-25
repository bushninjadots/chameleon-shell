import QtQuick
import QtQuick.Layouts
import qs.services
import Quickshell.Widgets
import qs.components
import "InkMath.js" as IM

// AlbumView — the owner's replacement for the prototype's Artist tab: the playing album built from MPD's local
// library (no online look-ups). Round 118 px cover with a double ring, album, artist, stats (tracks, length, year),
// then the tracklist; the playing track is Theme.signal. A row plays that track; "Play album" makes the album the queue.
Item {
    id: av
    required property var host
    readonly property var mpd: host.mpd
    readonly property string albumName: host.player.album
    readonly property string artistName: host.player.artist
    property var tracks: []
    property string _for: ""
    property bool looked: false
    readonly property real total: tracks.reduce((s, t) => s + (t.time || 0), 0)

    function load() {
        const key = albumName + "\n" + artistName
        if (!host.mpdReady || !albumName || key === _for) return
        _for = key; tracks = []; looked = false
        mpd.album(albumName, artistName, r => { if (av._for === key) { av.tracks = r; av.looked = true } })
    }
    onAlbumNameChanged: if (visible) load()
    onVisibleChanged: if (visible) load()
    Connections { target: av.host; function onMpdReadyChanged() { if (av.visible) av.load() } }

    ViewHeader { id: hdr; width: parent.width; host: av.host; label: qsTr("Album"); meta: av.tracks.length ? qsTr("from your library") : "" }
    Text {
        visible: av.tracks.length === 0
        anchors { top: hdr.bottom; topMargin: 40; left: parent.left; right: parent.right }
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: !av.host.mpdReady ? qsTr("Albums come from MPD's library.") : !av.albumName ? qsTr("This track has no album tag.") : av.looked ? qsTr("%1 is not in your library.").arg(av.albumName) : qsTr("Looking up %1…").arg(av.albumName)
        color: Theme.textSecondary
        font { family: Theme.font; pixelSize: av.host.tRow }
    }
    Flickable {
        id: fl
        visible: av.tracks.length > 0
        anchors { left: parent.left; right: parent.right; top: hdr.bottom; topMargin: 16; bottom: parent.bottom }
        contentHeight: col.height + 80
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: fl.width
            spacing: 4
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
                        LineIcon { anchors.centerIn: parent; visible: cov.status !== Image.Ready; width: 24; height: 24; name: "record"; color: Theme.muted }
                        Image {
                            id: cov
                            anchors { fill: parent; margins: 3 }
                            source: av.host.artUrl || CoverService.url(av.artistName, av.albumName)
                            sourceSize: Qt.size(236, 236)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            rotation: covMa.containsMouse ? 40 : 0
                            Behavior on rotation { NumberAnimation { duration: Theme.animMs(1200); easing.type: Easing.OutCubic } }
                        }
                        MouseArea { id: covMa; anchors.fill: parent; hoverEnabled: true }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text { Layout.fillWidth: true; text: av.albumName; textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; color: Theme.text; font { family: Theme.fontDisplay; pixelSize: av.host.tSub; weight: Font.DemiBold } }
                    Text { Layout.fillWidth: true; text: av.artistName; textFormat: Text.PlainText; elide: Text.ElideRight; color: Theme.textSecondary; font { family: Theme.font; pixelSize: av.host.tRow } }
                    Text {
                        Layout.topMargin: 6
                        textFormat: Text.PlainText
                        text: [qsTr("%1 tracks").arg(av.tracks.length), IM.fmtLong(av.total)].concat(av.tracks[0] && av.tracks[0].date ? [String(av.tracks[0].date).slice(0, 4)] : []).join("  ·  ")
                        color: Theme.textSecondary
                        font { family: Theme.fontMono; pixelSize: av.host.tMeta; features: { "tnum": 1 } }
                    }
                    Rectangle {
                        id: pill
                        Layout.topMargin: 6
                        Layout.preferredWidth: pillTxt.implicitWidth + 28; Layout.preferredHeight: 30; radius: 15
                        color: "transparent"; border.width: 1.5; border.color: Theme.prismPrimary
                        activeFocusOnTab: true
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Play album — replaces the queue")
                        function go() { av.mpd.replaceWith(av.tracks.map(t => t.file), 0); av.host.setTab(1) }
                        Keys.onReturnPressed: go()
                        Text { id: pillTxt; anchors.centerIn: parent; text: qsTr("Play album"); color: Theme.text; font { family: Theme.font; pixelSize: av.host.tMeta; weight: Font.DemiBold } }
                        FocusRing { shown: pill.activeFocus; controlRadius: 15 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pill.go() }
                    }
                }
            }
            ViewHeader { width: col.width; topPadding: 24; host: av.host; label: qsTr("Tracklist"); meta: "" }
            Repeater {
                model: av.tracks
                TrackRow {
                    required property var modelData
                    width: col.width
                    host: av.host
                    showArt: false
                    num: String(modelData.track_no || "·")
                    title: modelData.title
                    meta: modelData.artist !== av.artistName ? modelData.artist : ""
                    seconds: modelData.time
                    current: modelData.file === av.mpd.currentFile
                    onActivated: av.mpd.playFile(modelData.file)
                }
            }
        }
    }
}
