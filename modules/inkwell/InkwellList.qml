import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellList — what is in the list: up next, playlists, every song (paged as you turn), favourites, the artist and the
// albums, the lyrics, or what a search finds. Each item is { key, kind, title, sub, art, long, … }; act() does what its row asks.
// Without MPD only the song that plays (and its artist and lyrics) can be listed, and the list says so.
QtObject {
    id: list
    required property var host
    readonly property string tab: list.host.finding ? "find" : list.host.tab
    readonly property bool on: list.host.opening
    readonly property bool hasMpd: MpdService.isMpd
    property var items: []
    property int total: 0
    property bool loading: false
    property int gen: 0
    property int home: 0                       // the row that plays now
    signal rebuilt(bool fresh)

    readonly property string songKey: MprisService.title + "\n" + MprisService.artist
    readonly property string artistName: MprisService.primaryArtist
    readonly property var info: ArtistService.get(list.artistName)
    property var local: null
    property string _localFor: ""

    function song(t, id) {
        return { key: "s" + (id ?? t.id ?? t.file), kind: "song", title: t.title || t.file, sub: t.artist || "", file: t.file, id: t.id ?? -1, len: t.time || t.duration || 0 }
    }
    function playing(it) {
        if (!it) return false
        if (it.kind === "now") return true
        if (it.kind !== "song") return false
        return list.tab === "queue" ? it.id === MpdService.status.songid : it.file === MpdService.currentFile && it.file !== ""
    }
    function artOf(it) {
        if (!it) return ""
        if (it.kind === "now" || it.kind === "bio" || list.playing(it)) { if (it.kind !== "bio" || !it.photo) return MprisService.artUrl }
        if (it.photo) return it.photo.charAt(0) === "/" ? "file://" + it.photo : it.photo
        return MpdService.artUrl(it.file || it.first || "")
    }

    function publish(items, fresh) {
        list.items = items
        list.home = Math.max(0, items.findIndex(list.playing))
        list.rebuilt(fresh)
    }
    function reload(fresh) {
        if (!list.on) return
        list.gen++
        list.loading = false
        const t = list.tab
        if (t === "songs" || t === "find") { if (fresh) { list.total = 0; list.publish([], true) } list.more(true); return }
        if (t === "favs") {
            if (!MpdService.isMpd) { list.publish([], fresh); return }
            const g = list.gen
            list.loading = true
            if (fresh) list.publish([], true)
            MpdService.favs(r => { if (g !== list.gen) return; list.loading = false; list.publish(r.map(x => list.song(x)), fresh); MpdService.fetchArts(r.slice(0, 40).map(x => x.file)) })
            return
        }
        if (t === "queue") {
            const w = MpdService.isMpd ? MpdService.window : []
            list.publish(w.length ? w.map(x => list.song(x)) : MprisService.hasPlayer ? [{ key: "now", kind: "now", title: MprisService.title, sub: MprisService.artist, len: MprisService.length }] : [], fresh)
        } else if (t === "lists") {
            list.publish((MpdService.isMpd ? MpdService.playlists : []).map(p => ({ key: "p" + p.name, kind: "list", title: p.name, first: p.first,
                sub: I.count(p.count, qsTr("song"), qsTr("songs")) + (p.missing ? qsTr(", %1 missing").arg(p.missing) : "") })), fresh)
        } else if (t === "artist") list.artist(fresh)
        else if (t === "lyrics") {
            const s = LyricsService.synced
            list.publish(s.length ? s.map((l, i) => ({ key: "l" + i, kind: "line", title: l.text || "…", at: l.t, long: true }))
                       : LyricsService.plain.map((l, i) => ({ key: "l" + i, kind: "line", title: l || "…", at: -1, long: true })), fresh)
        }
    }
    function more(first) {
        if (list.loading || !MpdService.isMpd || (!first && list.items.length >= list.total)) return
        const g = list.gen, q = list.tab === "find" ? list.host.query.trim() : "", from = first ? 0 : list.items.length
        list.loading = true
        MpdService.songs(from, 60, q, r => {
            if (g !== list.gen) return
            list.loading = false
            list.total = r.total || 0
            const got = (r.items || []).map(x => list.song(x))
            MpdService.fetchArts(got.map(x => x.file))
            list.publish(from ? list.items.concat(got) : got, from === 0)
        })
    }
    function artist(fresh) {
        const n = list.artistName
        if (!n) { list.publish([], fresh); return }
        ArtistService.request(n)
        if (MpdService.isMpd && list._localFor !== n) {
            list._localFor = n; list.local = null
            MpdService.artist(n, r => {
                if (list._localFor !== n) return
                list.local = r
                MpdService.fetchArts((r.albums || []).map(a => a.first).filter(f => f))
                if (list.tab === "artist") list.reload(false)
            })
        }
        const known = list.info && !list.info.none ? list.info : null, own = list._localFor === n && list.local ? list.local.albums || [] : []
        const out = [{ key: "bio" + n, kind: "bio", title: n, long: true, photo: known ? known.image || "" : "", wiki: known ? known.wiki || "" : "",
            sub: known && known.bio ? I.firstSentence(known.bio) : ArtistService.loading === n ? qsTr("Looking them up…") : !known && !ArtistService.online ? qsTr("Online music lookups are turned off in Privacy.") : own.length ? qsTr("Their albums in your library are below.") : qsTr("Nothing more is known about them.") }]
        for (const a of own) out.push({ key: "a" + a.album, kind: "album", title: a.album || qsTr("Songs without an album"), first: a.first, files: a.files, sub: qsTr("In your library, %1").arg(I.count(a.count, qsTr("song"), qsTr("songs"))) + (a.date ? ", " + a.date : "") })
        if (known) for (const a of I.missingAlbums(known.albums, own.map(x => x.album), 40)) out.push({ key: "m" + a.title, kind: "release", title: a.title, mbid: a.mbid, photo: a.cover || "", sub: qsTr("Not in your library. ") + I.releaseTag(a) })
        list.publish(out, fresh)
    }

    // what a row can do: [{ a, t }]; the first is what a click or Enter does
    function deeds(it) {
        if (!it) return []
        switch (it.kind) {
        case "song": return list.playing(it) ? [] : [{ a: "play", t: qsTr("Play") }].concat(list.tab === "queue" ? [{ a: "next", t: qsTr("Play next") }, { a: "remove", t: qsTr("Remove") }] : [{ a: "next", t: qsTr("Play next") }])
        case "list": return [{ a: "play", t: qsTr("Play all") }]
        case "album": return [{ a: "play", t: qsTr("Play album") }]
        case "release": return it.mbid ? [{ a: "play", t: qsTr("Look it up") }] : []
        case "bio": return it.wiki ? [{ a: "play", t: qsTr("Read more on Wikipedia") }] : []
        }
        return []
    }
    function act(it, a) {
        if (!it) return
        const what = a || "play"
        if (it.kind === "line") { if (it.at >= 0 && list.host.media.seekable) list.host.media.seekTo(LyricsService.playFrom(it.at)); return }
        if (what === "remove") { MpdService.remove(it.id); return }
        if (what === "next") { if (list.tab === "queue") MpdService.moveNext(it.id); else MpdService.queueNext(it.file); return }
        if (it.kind === "now" || list.playing(it)) { list.host.togglePlay(); return }
        if (it.kind === "bio") { if (it.wiki) AppCatalog.open(it.wiki); return }
        if (it.kind === "release") { if (it.mbid) AppCatalog.open("https://musicbrainz.org/release-group/" + it.mbid); return }
        list.host.awaitSong()
        if (it.kind === "list") MpdService.loadPlay(it.title)
        else if (it.kind === "album") MpdService.replaceWith(it.files || [], 0)
        else if (list.tab === "queue") MpdService.playId(it.id)
        else MpdService.playFile(it.file)
    }

    readonly property string emptyText: {
        const t = list.tab, mpd = list.hasMpd, song = list.songKey   // first: they can fill the list the moment they are read
        if (list.items.length) return ""
        if (t === "lyrics") return !MprisService.hasPlayer ? qsTr("Nothing is playing.") : MprisService.live ? qsTr("Live radio has no lyrics.") : LyricsService.loading ? qsTr("Looking for the lyrics…") : !MprisService.online ? qsTr("Online lyrics are turned off in Privacy.") : LyricsService.none ? qsTr("No lyrics for this song.") : qsTr("Looking for the lyrics…")
        if (t === "artist") return MprisService.hasPlayer ? qsTr("This song doesn’t say who made it.") : qsTr("Nothing is playing.")
        if (!mpd) return t === "queue" ? qsTr("Nothing is playing. Start something in any music app.") : qsTr("Your own music shows here while MPD plays it.")
        if (list.loading) return qsTr("Loading…")
        return t === "find" ? (list.host.query.trim() ? qsTr("Nothing called that. Try an artist or an album.") : qsTr("Type a song, an artist or an album."))
            : t === "favs" ? qsTr("No favourites yet. Press the heart while a song plays.") : t === "lists" ? qsTr("No saved playlists yet.") : t === "queue" ? qsTr("The queue is empty. Pick a playlist or a song.") : qsTr("No songs found in your library.")
    }

    onTabChanged: list.reload(true)
    onOnChanged: if (list.on) list.reload(true)
    onSongKeyChanged: if (list.tab === "queue" || list.tab === "artist") list.reload(false); else list.home = Math.max(0, list.items.findIndex(list.playing))
    onInfoChanged: if (list.tab === "artist") list.reload(false)
    property Connections mpd: Connections {
        target: MpdService
        function onWindowChanged() { if (list.tab === "queue") list.reload(false) }
        function onStatusChanged() { if (list.tab === "queue" || list.tab === "songs") list.home = Math.max(0, list.items.findIndex(list.playing)) }
        function onPlaylistsChanged() { if (list.tab === "lists") list.reload(false) }
        function onLikesRevChanged() { if (list.tab === "favs") list.reload(false) }
        function onIsMpdChanged() { list.reload(true) }
    }
    property Connections words: Connections {
        target: LyricsService
        function onSyncedChanged() { if (list.tab === "lyrics") list.reload(true) }
        function onPlainChanged() { if (list.tab === "lyrics" && !LyricsService.synced.length) list.reload(true) }
    }
    property Timer typing: Timer { interval: 220; onTriggered: if (list.tab === "find") list.reload(true) }
    property Connections search: Connections { target: list.host; function onQueryChanged() { list.typing.restart() } }
}
