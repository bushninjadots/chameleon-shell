pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "ReactorGeom.js" as G

// ReactorTabs — the bar's right block: a tab rail (UP NEXT · PLAYLISTS · SONGS · FAVS · ARTIST, ⌕ opens the launcher
// search) over one compact row per tab. Queue, playlists, songs and favourites come from MPD (MpdService, held by the
// host while the bar is open); other players show an empty state that keeps the rail. SONGS and FAVS load when shown.
// The active tab again (its ▴), or its count chip, opens the whole list in ReactorShelf; ARTIST opens the artist page;
// ⌕ SEARCH opens the shelf's library search.
ColumnLayout {
    id: tabs
    required property var host
    property int tab: 0
    property var songs: null                 // { total, offset, items } (mpd.py songs 0 3)
    property var favs: null                  // [ items ] (mpd.py favs)
    readonly property bool mpd: MpdService.isMpd
    readonly property var names: [qsTr("Up next"), qsTr("Playlists"), qsTr("Songs"), qsTr("Favourites"), qsTr("Artist")]
    // as many cards as stay readable beside the "Show all" chip
    readonly property int cards: Math.max(1, Math.min(3, Math.floor((tabs.width - 112) / 180)))
    readonly property var kinds: ["next", "playlists", "songs", "favs", "artist"]
    readonly property string arrow: tabs.host.atTop ? "▾" : "▴"     // which way the shelf opens
    // the active tab again (or its count) opens the full list in the shelf
    function pick(i) {
        if (tabs.tab === i && tabs.kinds[i]) tabs.host.openShelf(tabs.host.shelfKind === tabs.kinds[i] ? "" : tabs.kinds[i])
        tabs.tab = i
    }
    spacing: 6

    function load() {
        if (!tabs.host.barOpen || !tabs.mpd) return
        if (tabs.tab === 2 && !tabs.songs) MpdService.songs(0, 3, "", r => { tabs.songs = r; MpdService.fetchArts((r.items || []).map(t => t.file)) })
        if (tabs.tab === 3 && (!tabs.favs || tabs.favsStale)) {
            tabs.favsStale = false
            MpdService.favs(r => { tabs.favs = r; MpdService.fetchArts(r.slice(0, 3).map(t => t.file)) })
        }
    }
    onTabChanged: tabs.load()
    onMpdChanged: { tabs.songs = null; tabs.favs = null; tabs.load() }
    property bool favsStale: false                        // a like changed: ask again, keeping the old row until then
    Connections { target: MpdService; function onLikesRevChanged() { tabs.favsStale = true; tabs.load() } }
    Connections {
        target: tabs.host
        function onShelfKindChanged() { const i = tabs.kinds.indexOf(tabs.host.shelfKind); if (i >= 0) tabs.tab = i }   // the tab under an open list is its own
        function onBarOpenChanged() { if (tabs.host.barOpen) { tabs.songs = null; tabs.favs = null; tabs.load() } }
    }

    component Key: Text {
        textFormat: Text.PlainText
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: ReactorState.textSub
    }
    // a chip that opens the whole list: outlined so it reads as a button, tinted on hover
    component More: Rectangle {
        id: more
        property string small: ""                        // how many the whole list holds
        property string kind: ""
        implicitWidth: moreCol.implicitWidth + 20
        implicitHeight: 44
        radius: Theme.corner(7)
        color: moreArea.containsMouse ? Qt.rgba(tabs.host.accent.r, tabs.host.accent.g, tabs.host.accent.b, 0.14) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.64)
        border.width: 1
        border.color: more.activeFocus ? Theme.signal : moreArea.containsMouse ? tabs.host.accent : Qt.rgba(tabs.host.accent.r, tabs.host.accent.g, tabs.host.accent.b, 0.45)
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Show all: %1").arg(more.small)
        Keys.onReturnPressed: tabs.host.openShelf(more.kind)
        Keys.onSpacePressed: tabs.host.openShelf(more.kind)
        ColumnLayout {
            id: moreCol
            anchors.centerIn: parent
            spacing: 0
            Text { Layout.alignment: Qt.AlignHCenter; text: qsTr("Show all %1").arg(tabs.arrow); color: Theme.text; font.family: Theme.fontMono; font.pixelSize: ReactorState.textSub; font.bold: true }
            Key { Layout.alignment: Qt.AlignHCenter; text: more.small }
        }
        MouseArea { id: moreArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tabs.host.openShelf(more.kind) }
    }
    component Empty: Key { Layout.fillWidth: true; elide: Text.ElideRight }

    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        Repeater {
            model: tabs.names
            Text {
                id: tb
                required property int index
                required property string modelData
                readonly property bool on: tabs.tab === tb.index
                // the active tab shows the arrow: click it again to open the whole list above the bar
                text: tb.modelData + (tb.on ? " " + (tabs.host.shelfKind === tabs.kinds[tb.index] ? "✕" : tabs.arrow) : "")
                color: tb.on ? Theme.signal : tbArea.containsMouse ? Theme.text : Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: ReactorState.textSub
                font.bold: tb.on
                activeFocusOnTab: true
                Accessible.role: Accessible.PageTab
                Accessible.name: tb.modelData
                Accessible.selected: tb.on
                Accessible.onPressAction: tabs.pick(tb.index)
                Keys.onSpacePressed: tabs.pick(tb.index)
                Keys.onReturnPressed: tabs.pick(tb.index)
                Keys.onRightPressed: tabs.tab = (tabs.tab + 1) % 5
                Keys.onLeftPressed: tabs.tab = (tabs.tab + 4) % 5
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -3
                    z: -1
                    visible: tb.on
                    radius: Theme.corner(6)
                    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; top: parent.bottom; topMargin: 2 }
                    height: 2
                    radius: 1
                    color: tb.activeFocus ? Theme.prismPrimary : Theme.signal
                    visible: tb.on || tb.activeFocus
                }
                ChameleonTooltip { visible: tbArea.containsMouse && tb.on; delay: 500; text: tabs.host.shelfKind === tabs.kinds[tb.index] ? qsTr("Close") : qsTr("Open the whole list") }
                MouseArea { id: tbArea; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tabs.pick(tb.index) }
            }
        }
        Item { Layout.fillWidth: true }
        Rectangle {                                      // search the library (opens the shelf in search mode)
            implicitWidth: srch.implicitWidth + 16
            implicitHeight: 24
            radius: 12
            color: srchArea.containsMouse ? Qt.rgba(tabs.host.accent.r, tabs.host.accent.g, tabs.host.accent.b, 0.14) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.68)
            border.width: 1
            border.color: activeFocus ? Theme.signal : srchArea.containsMouse ? tabs.host.accent : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Search your music library")
            Keys.onReturnPressed: tabs.host.openShelf("search")
            Key { id: srch; anchors.centerIn: parent; text: qsTr("⌕ Search"); color: srchArea.containsMouse ? tabs.host.accent : Theme.textSecondary }
            MouseArea { id: srchArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tabs.host.openShelf("search") }
        }
    }

    StackLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 46
        currentIndex: tabs.tab

        RowLayout {                                      // UP NEXT
            spacing: 10
            readonly property var next: MpdService.upNext
            Empty { visible: !tabs.mpd || parent.next.length === 0; text: tabs.mpd ? qsTr("Nothing queued after this track") : qsTr("This player doesn't share its queue") }
            Repeater {
                model: tabs.mpd ? parent.next.slice(0, tabs.cards) : []
                ReactorCard {
                    required property var modelData
                    host: tabs.host
                    art: MpdService.artUrl(modelData.file)
                    title: modelData.title || ""
                    sub: modelData.artist || G.fmt(modelData.time)
                    onPicked: MpdService.playId(modelData.id)
                }
            }
            More {
                visible: tabs.mpd && parent.next.length > tabs.cards
                kind: "next"
                small: G.count(parent.next.length, qsTr("song"), qsTr("songs"))
            }
        }
        RowLayout {                                      // PLAYLISTS
            spacing: 10
            readonly property var lists: MpdService.playlists          // stored + .m3u files in the library
            Empty { visible: !tabs.mpd || parent.lists.length === 0; text: tabs.mpd ? qsTr("No saved playlists") : qsTr("Playlists show when MPD is playing") }
            Repeater {
                model: tabs.mpd ? parent.lists.slice(0, tabs.cards) : []
                ReactorCard {
                    required property var modelData
                    host: tabs.host
                    art: MpdService.artUrl(modelData.first)
                    title: modelData.name
                    sub: G.count(modelData.count, qsTr("song"), qsTr("songs")) + (modelData.missing ? qsTr(" · %1 missing").arg(modelData.missing) : "")
                    onPicked: MpdService.loadPlay(modelData.name)
                }
            }
            More { kind: "playlists"; visible: tabs.mpd && parent.lists.length > tabs.cards; small: G.count(parent.lists.length, qsTr("playlist"), qsTr("playlists")) }
        }
        RowLayout {                                      // SONGS (A–Z)
            spacing: 10
            Empty { visible: !tabs.mpd || !tabs.songs || tabs.songs.items.length === 0; text: !tabs.mpd ? qsTr("Your songs show when MPD is playing") : tabs.songs ? qsTr("The library is empty") : qsTr("Loading…") }
            Repeater {
                model: tabs.mpd && tabs.songs ? tabs.songs.items.slice(0, tabs.cards) : []
                ReactorCard {
                    required property var modelData
                    host: tabs.host
                    art: MpdService.artUrl(modelData.file)
                    title: modelData.title
                    sub: modelData.artist || G.fmt(modelData.duration)
                    onPicked: MpdService.playFile(modelData.file)
                }
            }
            More { kind: "songs"; visible: tabs.mpd && !!tabs.songs && tabs.songs.total > 0; small: tabs.songs ? G.count(tabs.songs.total, qsTr("song"), qsTr("songs")) : "" }
        }
        RowLayout {                                      // FAVS
            spacing: 10
            Empty { visible: !tabs.mpd || !tabs.favs || tabs.favs.length === 0; text: !tabs.mpd ? qsTr("Favourites show when MPD is playing") : tabs.favs ? qsTr("No favourites yet: click the heart by a song") : qsTr("Loading…") }
            Repeater {
                model: tabs.mpd && tabs.favs ? tabs.favs.slice(0, tabs.cards) : []
                ReactorCard {
                    required property var modelData
                    host: tabs.host
                    readonly property bool now: modelData.file === MpdService.currentFile
                    art: MpdService.artUrl(modelData.file)
                    title: modelData.title
                    sub: now ? qsTr("Playing now") : (modelData.artist || "")
                    current: now
                    onPicked: MpdService.playFile(modelData.file)
                }
            }
            More { kind: "favs"; visible: tabs.mpd && !!tabs.favs && tabs.favs.length > tabs.cards; small: tabs.favs ? G.count(tabs.favs.length, qsTr("song"), qsTr("songs")) : "" }
        }
        ReactorArtistRow { host: tabs.host; active: tabs.tab === 4 }
    }
}
