pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "ReactorGeom.js" as G

// ReactorShelf — the content of the island that grows out of the tendril bar above the tab block (below it for top
// corners): UP NEXT, PLAYLISTS, SONGS (A–Z, paged as you scroll), FAVS, SEARCH (the whole MPD library, live as you
// type), the ARTIST page or CUSTOMIZE (the ⚙ beside the dial). The island itself is drawn by the shader (a smooth union with the bar, on the host's shelf
// spring); this item only fades and slides its content in after it. Esc or ✕ closes it; picking a row plays it.
Item {
    id: shelf
    required property var host
    readonly property bool down: shelf.host.atTop
    readonly property real s: Math.max(0, Math.min(1.08, shelf.host.shelf))
    readonly property string kind: shelf.host.shelfKind || shelf._lastKind
    property string _lastKind: ""
    property var rows: []
    property int total: 0
    property int gen: 0
    property bool loading: false
    property string query: ""
    readonly property bool paged: shelf.kind === "songs" || shelf.kind === "search"
    readonly property bool artist: shelf.kind === "artist"
    readonly property bool custom: shelf.kind === "customize"
    readonly property bool page: shelf.artist || shelf.custom             // no filter, no list
    readonly property string titleText: ({ next: qsTr("Up next"), playlists: qsTr("Playlists"), songs: qsTr("All songs"), favs: qsTr("Favourites"), search: qsTr("Search your music"), artist: qsTr("About the artist"), customize: qsTr("Music bar settings") })[shelf.kind] || ""
    // the height the island wants: a short list is short (capped at seven whole rows). While a page reloads it keeps the
    // height it had, so a search doesn't jump to full height and back (R-1); a first load opens full (search: short).
    readonly property real fitH: Math.min(G.SHELF_MAX, Math.max(150, G.SHELF_HEAD + (shelf.hinted ? G.SHELF_HINT : 0) + Math.max(1, Math.min(7, shelf.rows.length)) * G.SHELF_ROW))
    readonly property bool hinted: shelf.rows.length > 0 && shelf.kind !== "playlists" && shelf.kind !== "next"
    readonly property bool reloading: shelf.paged && shelf.loading && !shelf.rows.length
    property real heldH: 0
    onFitHChanged: if (!shelf.reloading) shelf.heldH = shelf.fitH
    onKindChanged: shelf.heldH = 0
    readonly property real wantH: shelf.custom ? customPage.implicitHeight + 78 : !shelf.reloading ? shelf.fitH : shelf.heldH > 0 ? shelf.heldH : shelf.kind === "search" ? 150 : G.SHELF_MAX
    property real swap: 1                                // 0 → 1 when the list changes under an open island
    NumberAnimation { id: swapIn; target: shelf; property: "swap"; from: 0; to: 1; duration: Theme.animMs(240); easing.type: Easing.OutCubic }
    visible: shelf.s > 0.004
    clip: true

    function matches(t) {
        const q = shelf.query.trim().toLowerCase()
        return !q || [t.title, t.name, t.artist, t.album].some(v => String(v || "").toLowerCase().indexOf(q) >= 0)
    }
    function reload() { shelf.gen++; shelf.rows = []; shelf.total = 0; shelf.loading = false; shelf.more() }
    function more() {
        if (!MpdService.isMpd || !shelf.kind || shelf.page) return
        const g = shelf.gen
        if (shelf.paged) {
            if (shelf.loading || (shelf.total > 0 && shelf.rows.length >= shelf.total)) return
            shelf.loading = true
            MpdService.songs(shelf.rows.length, 60, shelf.query.trim(), r => {
                if (g !== shelf.gen) return
                shelf.loading = false
                shelf.rows = shelf.rows.concat(r.items || [])
                shelf.total = r.total || 0
                MpdService.fetchArts((r.items || []).map(t => t.file))
            })
        } else if (shelf.kind === "favs") {
            MpdService.favs(r => {
                if (g !== shelf.gen) return
                shelf.rows = r.filter(shelf.matches)
                shelf.total = shelf.rows.length
                MpdService.fetchArts(shelf.rows.slice(0, 40).map(t => t.file))
            })
        } else {
            shelf.rows = (shelf.kind === "playlists" ? MpdService.playlists : MpdService.upNext).filter(shelf.matches)
            shelf.total = shelf.rows.length
        }
    }
    function card(t, i) {
        if (shelf.kind === "playlists") return { num: "", art: MpdService.artUrl(t.first), title: t.name, sub: G.count(t.count, qsTr("song"), qsTr("songs")) + (t.missing ? qsTr(" · %1 missing").arg(t.missing) : ""), now: false }
        if (shelf.kind === "next") return { num: String(i + 1), art: MpdService.artUrl(t.file), title: t.title, sub: [t.artist, G.fmt(t.time)].filter(x => x).join(" · "), now: false }
        const now = t.file === MpdService.currentFile
        return { num: "", art: MpdService.artUrl(t.file),
                 title: t.title, sub: now ? qsTr("Playing now") : [t.artist, G.fmt(t.duration)].filter(x => x).join(" · "), now: now }
    }
    function pick(t) {
        if (shelf.kind === "playlists") MpdService.loadPlay(t.name)
        else if (shelf.kind === "next") MpdService.playId(t.id)
        else MpdService.playFile(t.file)
    }
    Connections {
        target: shelf.host
        function onShelfKindChanged() {
            if (!shelf.host.shelfKind) return
            if (shelf.s > 0.5 && Theme.animMs(240) > 0) swapIn.restart()      // switching lists: crossfade in place
            shelf._lastKind = shelf.host.shelfKind
            field.text = ""
            shelf.query = ""
            shelf.reload()
            if (shelf.host.shelfKind === "search") field.forceActiveFocus()
            else if (shelf.page) body.forceActiveFocus()
            else list.forceActiveFocus()
        }
    }
    Connections {                                        // the queue and playlists change under an open shelf
        target: MpdService
        enabled: shelf.visible && !shelf.paged && shelf.kind !== "favs"
        function onWindowChanged() { shelf.more() }
        function onPlaylistsChanged() { shelf.more() }
    }
    Connections {
        target: MpdService
        enabled: shelf.visible && shelf.kind === "favs"
        function onLikesRevChanged() { shelf.more() }
    }
    Timer { id: debounce; interval: 220; onTriggered: { shelf.query = field.text; shelf.reload() } }

    // the surface is the shader's (ReactorFlow grows it out of the bar as one island); the content follows it out
    Item {
        id: body
        width: shelf.width
        height: shelf.height
        transform: Translate { y: (1 - Math.min(1, shelf.s)) * shelf.host.shelfH * (shelf.down ? -1 : 1) }   // rides the island's edge
        opacity: Math.max(0, Math.min(1, (shelf.s - 0.55) / 0.4))
        Keys.onEscapePressed: shelf.host.closeShelf()

        Rectangle {
            x: 16; width: Math.max(0, parent.width - 32)
            y: 1; height: 1
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
            Accessible.ignored: true
        }
        PointerInkLayer { anchors.fill: parent; z: 55; active: shelf.visible && shelf.s > 0.5 }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            anchors.topMargin: shelf.down ? 22 : 14
            anchors.bottomMargin: shelf.down ? 14 : 22
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text { textFormat: Text.PlainText; text: shelf.titleText; color: Theme.text; font.family: Theme.fontDisplay; font.pixelSize: ReactorState.textMain + 1; font.weight: Font.DemiBold }
                Item { Layout.fillWidth: true; visible: shelf.page }
                Rectangle {
                    visible: !shelf.page
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: Theme.corner(7)
                    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                    border.width: 1
                    border.color: field.activeFocus ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
                    TextInput {
                        id: field
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: ReactorState.textSub
                        clip: true
                        activeFocusOnTab: true
                        Accessible.role: Accessible.EditableText
                        Accessible.name: shelf.paged ? qsTr("Search by title, artist or album") : qsTr("Find in this list")
                        onTextChanged: debounce.restart()
                        Keys.onEscapePressed: shelf.host.closeShelf()
                        Keys.onDownPressed: list.forceActiveFocus()
                        Keys.onReturnPressed: if (shelf.rows.length) shelf.pick(shelf.rows[0])
                    }
                    Text {
                        anchors.fill: field
                        verticalAlignment: Text.AlignVCenter
                        visible: !field.text
                        text: shelf.paged ? qsTr("Title, artist or album…") : qsTr("Find in this list…")
                        elide: Text.ElideRight
                        color: Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: ReactorState.textSub
                    }
                }
                Text {
                    visible: !shelf.page
                    text: shelf.loading && !shelf.rows.length ? qsTr("…") : shelf.kind === "playlists" ? G.count(shelf.total, qsTr("playlist"), qsTr("playlists")) : G.count(shelf.total, qsTr("song"), qsTr("songs"))
                    color: Theme.textSecondary
                    font.family: Theme.fontMono
                    font.pixelSize: ReactorState.textSub
                }
                ReactorCloseChip { host: shelf.host; onPicked: shelf.host.closeShelf() }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
                Accessible.ignored: true
            }
            ReactorArtistPage {
                visible: shelf.artist
                Layout.fillWidth: true
                Layout.fillHeight: true
                host: shelf.host
                active: shelf.artist && shelf.visible
            }
            Flickable {                                  // scrolls on a short bar, where the page is one long column
                visible: shelf.custom
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: customPage.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ReactorCustomize { id: customPage; width: parent.width; host: shelf.host }
            }
            ListView {
                id: list
                visible: !shelf.page
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: shelf.rows
                boundsBehavior: Flickable.StopAtBounds
                keyNavigationEnabled: true
                activeFocusOnTab: true
                onAtYEndChanged: if (list.atYEnd && shelf.paged) shelf.more()
                Keys.onEscapePressed: shelf.host.closeShelf()
                Keys.onReturnPressed: if (list.currentIndex >= 0) shelf.pick(shelf.rows[list.currentIndex])
                Keys.onPressed: e => {                   // N: play the selected song next
                    const t = shelf.rows[list.currentIndex]
                    if (e.key === Qt.Key_N && t && t.file && shelf.kind !== "next") { MpdService.queueNext(t.file); e.accepted = true }
                }
                opacity: shelf.swap
                transform: Translate { y: (1 - shelf.swap) * 8 }
                delegate: ReactorCard {
                    id: row
                    required property int index
                    required property var modelData
                    readonly property var c: shelf.card(row.modelData, row.index)
                    // rows rise in one after another as the island opens
                    readonly property real enter: row.index > 9 ? 1 : Math.max(0, Math.min(1, (shelf.s - 0.62 - row.index * 0.013) / 0.25))
                    width: ListView.view.width
                    opacity: row.enter
                    transform: Translate { y: (1 - row.enter) * 10 }
                    queueable: !!row.modelData.file && shelf.kind !== "next"
                    onQueueNext: MpdService.queueNext(row.modelData.file)
                    host: shelf.host
                    num: row.c.num
                    art: row.c.art
                    title: row.c.title || ""
                    sub: row.c.sub
                    current: row.c.now
                    selected: row.ListView.isCurrentItem && list.activeFocus
                    onPicked: shelf.pick(row.modelData)
                }
                Text {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    textFormat: Text.PlainText
                    text: !MpdService.isMpd ? qsTr("Your music shows here when MPD is playing") : shelf.loading ? qsTr("Loading…") : shelf.query ? qsTr("Nothing matches “%1”").arg(shelf.query)
                        : shelf.kind === "next" ? qsTr("Nothing queued after this track") : shelf.kind === "playlists" ? qsTr("No saved playlists yet") : shelf.kind === "favs" ? qsTr("No favourites yet: click the heart by a song") : qsTr("Nothing here yet")
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: ReactorState.textSub
                }
                Rectangle {                              // scroll position
                    visible: list.contentHeight > list.height
                    x: list.width - 2
                    y: list.visibleArea.yPosition * list.height
                    width: 2
                    height: Math.max(16, list.visibleArea.heightRatio * list.height)
                    color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.3)
                }
            }
            Text {                                       // keyboard hint
                visible: shelf.hinted
                Layout.preferredHeight: G.SHELF_HINT - 8
                verticalAlignment: Text.AlignVCenter
                text: qsTr("Enter plays the selected song. N plays it next.")
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.sizeLg
            }
        }
    }
}
