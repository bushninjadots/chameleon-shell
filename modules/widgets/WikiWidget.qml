pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../../components/FileUrl.js" as FileUrl
import "games"
import "music"
import "../../services/week/SongRules.js" as Songs
import "../../services/widgets/WikiLayout.js" as WL

// WikiWidget — Artist wiki: a page about whoever is playing (ArtistService: Wikipedia and MusicBrainz, only the artist's name
// is sent). It turns to the next artist with the song, in ink, and stays on the last one when nothing plays. Three layouts:
// page (story, members, records), short (the facts and the first lines) and records (every record in order). A browser is
// left out unless the widget asks for it: its "artist" is often a channel.
Item {
    id: root
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null
    property var widgetData: ({})
    property var framePointer: null
    property color accentPrimary: Theme.prismPrimary
    property bool isFrameless: false

    readonly property string style: ["page", "short", "records"].includes(widgetData?.style) ? widgetData.style : "page"
    readonly property bool motionOn: widgetVisual ? widgetVisual.motionOn : !Theme.reducedMotion
    readonly property bool inked: motionOn && !InkLevel.plain
    readonly property bool gpu: widgetVisual ? widgetVisual.masks : false
    readonly property bool contour: Boolean(widgetVisual?.contour)
    readonly property color contourColor: widgetVisual?.contourColor ?? Theme.base
    readonly property bool onPicture: false                          // GamesLabel: these words are on the widget
    readonly property color words: widgetInk.text
    readonly property bool still: WidgetLayoutService.editMode

    // ── who ──
    readonly property bool trackNow: MprisService.primaryArtist !== "" && !MprisService.untagged && (!MprisService.browser || widgetData?.browsers === "count")
    readonly property bool heardNow: MprisService.playing && trackNow
    readonly property string now: trackNow ? [MprisService.primaryArtist, MprisService.named ? MprisService.title : "", MprisService.album].join("\n") : ""
    property string kept: ""
    onNowChanged: Qt.callLater(keep)             // title and artist change one after the other
    function keep() { if (now) kept = now }
    Component.onCompleted: { keep(); ask() }
    readonly property var last: kept ? null : Songs.last(WeekService.days)
    readonly property var parts: kept ? kept.split("\n") : last ? [last.artist, last.title, last.album] : ["", "", ""]
    readonly property string artist: parts[0]
    readonly property string song: parts[1]
    readonly property string album: parts[2]
    readonly property var info: ArtistService.words(artist)
    readonly property bool found: info !== null && !info.none
    readonly property bool failed: !info && artist !== "" && ArtistService.failed === artist
    readonly property var records: found ? info.albums : []
    readonly property int record: WL.record(records, album)
    readonly property int played: Songs.byArtist(WeekService.days, artist)
    readonly property var story: !found ? [] : (info.story || []).length ? info.story : info.bio ? [["", info.bio]] : []
    function ask() { if (visible && artist) ArtistService.request(artist) }
    onArtistChanged: { tab = "story"; Qt.callLater(ask); if (motionOn && visible) appear.restart() }
    onVisibleChanged: ask()
    Connections { target: ArtistService; function onOnlineChanged() { root.ask() } }
    Timer { interval: 60000; repeat: true; running: root.visible && root.failed && ArtistService.online; onTriggered: root.ask() }

    // the photo; without one the cover of what plays. The last one stays until the next is known, a second at most
    property var face: ["", ""]
    readonly property var facing: [artist, found && info.image ? FileUrl.of(info.image) : (info ? !info.early : failed || !ArtistService.online) && trackNow ? String(MprisService.artUrl) : "", failed || (info && !info.early) ? "known" : ""]
    onFacingChanged: Qt.callLater(turn)
    function turn() {
        if (facing[0] === face[0] && facing[1] === face[1]) return
        if (facing[1] || facing[2] || !face[0] || late.done === artist) face = facing.slice(0, 2)
        else late.restart()
    }
    Timer { id: late; property string done: ""; interval: 1000; onTriggered: { done = root.artist; root.turn() } }

    property string tab: "story"
    readonly property var tabs: [{ v: "story", t: qsTr("Story"), on: story.length > 0 }, { v: "members", t: qsTr("Members"), on: found && (info.members || []).length > 0 }, { v: "records", t: qsTr("Records"), on: records.length > 0 }].filter(t => t.on)
    readonly property string open: tabs.some(t => t.v === tab) ? tab : tabs[0]?.v ?? ""

    readonly property string note: found ? (style === "page" && !tabs.length ? qsTr("Wikipedia has no article about %1.").arg(info.name) : "")
        : !artist ? qsTr("Play something, and the page of its artist opens here.")
        : info ? qsTr("No page about this artist. Smaller ones often have none yet.")
        : !ArtistService.online ? qsTr("Online music lookups are turned off in Privacy.")
        : failed ? qsTr("Wikipedia and MusicBrainz can't be reached. Trying again soon.") : qsTr("Looking up %1…").arg(artist)
    readonly property var plan: WL.plan(style, page.width, page.height, { meta: Theme.sizeLg })
    NumberAnimation { id: appear; target: page; property: "opacity"; from: 0; to: 1; duration: Theme.animMs(420); easing.type: Easing.OutCubic; onStopped: page.opacity = 1 }

    InkPicture {
        id: photo
        x: page.x; y: page.y; z: 1
        visible: root.artist !== ""
        width: root.plan.pic; height: root.plan.pic
        inked: root.inked && root.gpu
        name: root.face[0]
        source: root.face[1]
    }
    Item {
        id: page
        anchors { fill: parent; margins: root.isFrameless ? 0 : 6 }

        Column {
            id: head
            visible: root.artist !== ""
            x: root.plan.x; width: root.plan.w
            readonly property real room: (root.plan.tabs < 0 && !root.plan.records ? parent.height : root.plan.pic) - top_.height - name.height
            readonly property int lines: Math.max(0, Math.floor((room - 4) / root.plan.line))
            Row {
                id: top_
                visible: root.song !== "" && root.plan.pic >= 60
                height: visible ? Math.round(root.plan.line + 4) : 0
                spacing: 8
                LineIcon { anchors.verticalCenter: parent.verticalCenter; width: 14; height: 14; name: "note"; color: root.accentPrimary }
                GamesLabel { host: root; anchors.verticalCenter: parent.verticalCenter; width: root.plan.w - 22; maximumLineCount: 1; text: root.song; font { pixelSize: root.plan.meta; weight: Font.Bold } Accessible.role: Accessible.StaticText; Accessible.name: (root.heardNow ? qsTr("Playing now: %1") : qsTr("Last played: %1")).arg(text) }
            }
            GamesLabel {
                id: name
                host: root; strong: true
                width: parent.width
                text: root.found ? root.info.name : root.artist
                maximumLineCount: root.plan.pic >= 120 ? 2 : 1
                lineHeight: 0.95
                bottomPadding: 4
                font { pixelSize: root.plan.name; letterSpacing: -root.plan.name * 0.03 }
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }
            Repeater {
                id: known
                model: !root.found ? [] : WL.facts(root.info).slice(0, root.style === "short" ? 2 : 3).concat(root.played > 0 && root.style !== "short" ? [root.played === 1 ? qsTr("Played by you once") : qsTr("Played by you %1 times").arg(root.played)] : []).slice(0, root.style === "short" ? Math.max(1, head.lines - 3) : head.lines)
                GamesLabel { id: fact; required property string modelData; host: root; width: head.width; height: root.plan.line; maximumLineCount: 1; text: modelData; font.pixelSize: root.plan.meta; Accessible.role: Accessible.StaticText; Accessible.name: text }
            }
            GamesLabel {   // the short layout: as many lines of the story as there is room for
                readonly property int room: Math.floor((head.room - 14) / root.plan.line) - known.count - (link.visible ? 1 : 0)
                visible: root.found && root.plan.tabs < 0 && !root.plan.records && root.style !== "records" && room > 0 && root.story.length > 0
                host: root
                topPadding: 6; bottomPadding: 6
                width: parent.width
                maximumLineCount: Math.max(1, room)
                text: root.info?.bio || root.story[0]?.[1] || ""
                font.pixelSize: root.plan.meta
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }
        GamesLabel {
            host: root
            visible: root.note !== ""
            readonly property bool under: root.plan.tabs >= 0 && root.artist !== ""
            x: root.artist === "" || under ? 0 : root.plan.x
            y: root.artist === "" ? 0 : under ? root.plan.tabs + 8 : head.height
            width: parent.width - x; height: Math.max(0, parent.height - y)
            text: root.note
            verticalAlignment: root.artist === "" ? Text.AlignVCenter : Text.AlignTop
            font.pixelSize: root.plan.meta
            color: root.words
            Accessible.role: Accessible.StaticText
            Accessible.name: text
        }

        Rectangle { visible: tabRow.visible; y: tabRow.y + tabRow.height - 1; width: parent.width; height: 1; color: root.words; opacity: 0.25 }
        WordTabs {
            id: tabRow
            visible: root.found && root.plan.tabs >= 0 && root.tabs.length > 0
            host: root
            x: -8; y: root.plan.tabs
            choices: root.tabs
            current: root.open
            onPicked: v => root.tab = v
        }
        Loader {
            active: tabRow.visible && root.open !== ""
            y: root.plan.body?.y ?? 0; width: parent.width; height: root.plan.body?.h ?? 0
            sourceComponent: root.open === "story" ? storyPart : root.open === "members" ? membersPart : recordsPart
        }
        Component { id: storyPart; WikiStory { host: root } }
        Component { id: membersPart; WikiMembers { host: root } }
        Component { id: recordsPart; WikiRecords { host: root } }
        Loader {
            active: root.found && root.plan.records !== null && root.records.length > 0
            y: root.plan.records?.y ?? 0; width: parent.width; height: root.plan.records?.h ?? 0
            sourceComponent: WikiShelf { host: root }
        }
        PanelAction {
            id: link
            visible: root.found && root.info.wiki !== "" && root.style !== "records" && (root.plan.foot >= 0 || head.lines >= 5)
            enabled: !root.still
            x: root.plan.foot >= 0 ? 0 : root.plan.x
            y: root.plan.foot >= 0 ? root.plan.foot : Math.min(parent.height - height, head.height)
            width: said.implicitWidth; height: said.implicitHeight + 2
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            label: qsTr("Open on Wikipedia")
            onActivated: AppCatalog.open(root.info.wiki)
            GamesLabel { id: said; host: root; wrapMode: Text.NoWrap; text: qsTr("Open on Wikipedia"); font { pixelSize: root.plan.meta; weight: Font.Bold; underline: link.containsMouse } }
        }
    }
}
