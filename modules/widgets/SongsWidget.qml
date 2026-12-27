pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import qs.components
import "games"
import "week"
import "music"
import "../../services/week/WeekRules.js" as Rules
import "../../services/week/SongRules.js" as Songs
import "../../services/widgets/SongsLayout.js" as SL

// SongsWidget — Your songs: how often you played each song (the history of WeekService). A play is half of a song heard.
// Three layouts: top (the most played ones, a click opens one song's own numbers), song (the numbers of the song that is
// playing) and strip (one low line with the first few). The rings only show what the numbers beside them say.
Item {
    id: root
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null
    property var widgetData: ({})
    property var framePointer: null
    property color accentPrimary: Theme.prismPrimary

    readonly property string style: ["top", "song", "strip"].includes(widgetData?.style) ? widgetData.style : "top"
    readonly property bool motionOn: widgetVisual ? widgetVisual.motionOn : !Theme.reducedMotion
    readonly property bool inked: motionOn && !InkLevel.plain
    readonly property bool gpu: widgetVisual ? widgetVisual.masks : false
    readonly property bool contour: Boolean(widgetVisual?.contour)
    readonly property color contourColor: widgetVisual?.contourColor ?? Theme.base
    readonly property bool onPicture: false                          // GamesLabel: these words are on the wallpaper
    readonly property color words: widgetInk.text
    readonly property var tones: [widgetData?.tone === "mono" ? words : accentPrimary, words, words]
    readonly property int over: -1                                   // WeekDots: no ring is pointed at
    readonly property bool still: WidgetLayoutService.editMode

    // ── which song, which days ──
    SystemClock { id: clock; precision: SystemClock.Minutes; enabled: root.visible }      // by the hour, a computer that slept past midnight would show yesterday for up to an hour
    readonly property string today: Rules.key(clock.date)
    readonly property int weekday: Rules.dayIndex(clock.date)
    readonly property var days: WeekService.days
    readonly property bool empty: !Songs.has(days)
    property string span: "w"
    property var picked: null                                        // { title, artist } of the song that was clicked
    readonly property var playing: WeekService.song !== "" ? { title: WeekService.song, artist: WeekService.artist, album: MprisService.album } : null
    property var heard: null                                         // what played last
    onPlayingChanged: if (playing && (!heard || heard.title !== playing.title || heard.artist !== playing.artist)) heard = playing
    Component.onCompleted: { if (playing) heard = playing; Qt.callLater(lay) }
    onStyleChanged: picked = null
    readonly property var shown: picked || heard || Songs.last(days)
    readonly property bool single: (style === "song" || picked !== null) && shown !== null
    readonly property string look: single ? "song" : style === "strip" ? "strip" : "top"

    readonly property var when: Songs.range(days, style === "strip" ? "w" : span, today, weekday)
    readonly property var list: single ? [] : Songs.top(days, when.a, when.b)
    readonly property var one: single ? Songs.song(days, shown.title, shown.artist, today, weekday) : null
    readonly property int place: single ? Songs.top(days, Songs.range(days, "w", today, weekday).a, today).findIndex(s => s.title === shown.title && s.artist === shown.artist) + 1 : 0
    readonly property string sub: {
        const fresh = span === "w" ? Songs.fresh(days, list, when.a) : 0
        return [qsTr("%1 of %2 %3").arg(Songs.plays(Songs.sum(list))).arg(list.length === 1 ? qsTr("1 song") : qsTr("%1 songs").arg(list.length)).arg(when.label), fresh > 0 ? qsTr("%1 new to you").arg(fresh) : ""].filter(Boolean).join(", ")
    }
    readonly property var plan: SL.plan(look, width, height, { meta: Theme.sizeLg, songs: list.length })
    // its own cover while it plays; the rest by artist and album. Without an album nothing is asked for: it may be a video
    function art(s) {
        if (!s) return ""
        if (playing && s.title === playing.title && s.artist === playing.artist && String(MprisService.artUrl)) return String(MprisService.artUrl)
        return s.album ? CoverService.url(s.artist, s.album, "") : ""
    }

    // ── the rings ──
    readonly property var points: {
        if (empty) return []
        if (look === "song") return plan.chart && one ? SL.weeks(plan.chart, one.weeks) : []
        if (look !== "top" || !list.length) return []
        const lead = plan.rings ? SL.lines([{ x: plan.rings.x, y: plan.rings.y + 7, w: plan.rings.w, n: list[0].plays, tone: 4 }]) : []
        const at = plan.rows?.dots
        return lead.concat(at ? SL.lines(list.slice(1, 1 + plan.rows.n).map((s, i) => ({ x: at.x, y: plan.rows.y + (i + 0.5) * plan.rows.h, w: at.w, n: s.plays, tone: 3 }))) : [])
    }
    property string was: ""
    readonly property string scene: [look, span, single ? shown.title + shown.artist : ""].join("\n")
    onPointsChanged: Qt.callLater(lay)
    function lay() { const s = scene; field.show(points, s !== was); was = s }      // ink from one view to the next; a resize only moves them
    onSceneChanged: if (motionOn && visible) appear.restart()
    NumberAnimation { id: appear; target: page; property: "opacity"; from: 0; to: 1; duration: Theme.animMs(320); easing.type: Easing.OutCubic; onStopped: page.opacity = 1 }

    WeekDots { id: field; anchors.fill: parent; host: root; inked: root.inked }

    // ── the top row ──
    PanelAction {
        id: back
        visible: root.picked !== null && root.style !== "song" && !root.empty
        width: backRow.width + 14; height: 28; x: -4
        enabled: !root.still
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        label: qsTr("Back to your songs")
        onActivated: root.picked = null
        Rectangle { anchors.fill: parent; radius: Theme.corner(6); color: root.words; opacity: back.containsMouse ? 0.13 : 0 }
        Row {
            id: backRow
            x: 4; anchors.verticalCenter: parent.verticalCenter; spacing: 6
            LineIcon { anchors.verticalCenter: parent.verticalCenter; width: 13; height: 13; name: "chevron"; rotation: 90; color: root.words }
            GamesLabel { host: root; text: qsTr("Your songs"); wrapMode: Text.NoWrap; font { pixelSize: root.plan.meta; weight: Font.Bold } }
        }
    }
    Row {
        visible: !back.visible && root.look !== "strip"
        height: 28; spacing: 8
        LineIcon { visible: root.single; anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; name: "note"; color: root.tones[0] }
        GamesLabel { host: root; height: 28; verticalAlignment: Text.AlignVCenter; wrapMode: Text.NoWrap; text: !root.single ? qsTr("Your songs") : root.playing ? qsTr("Playing now") : qsTr("Last played"); font { pixelSize: root.plan.meta; weight: Font.Bold } }
    }
    WordTabs {
        visible: root.look === "top" && !root.empty && root.width >= 230
        host: root
        anchors { right: parent.right; rightMargin: -8 }
        choices: [{ v: "w", t: qsTr("Week") }, { v: "m", t: qsTr("Month") }, { v: "a", t: qsTr("All") }]
        current: root.span
        onPicked: v => root.span = v
    }
    GamesLabel {
        host: root
        visible: root.empty || !!WeekService.error
        y: root.look === "strip" ? 0 : 32
        width: parent.width; height: Math.max(0, parent.height - y)
        verticalAlignment: root.look === "strip" ? Text.AlignVCenter : Text.AlignTop
        text: WeekService.error ? "[!] " + WeekService.error : root.width * root.height < 40000 ? qsTr("Counting from today.")
            : qsTr("Counting from today. A song counts once you have heard half of it, and your most played ones will show up here.")
        color: WeekService.error ? root.widgetInk.warning : root.words
        font.pixelSize: root.plan.meta
        Accessible.role: Accessible.StaticText
        Accessible.name: text
    }

    Item {
        id: page
        anchors.fill: parent
        visible: !root.empty && !WeekService.error
        GamesLabel { visible: root.look === "top" && root.plan.sub; host: root; y: 28; width: parent.width; maximumLineCount: 1; text: root.sub; font.pixelSize: root.plan.meta; Accessible.role: Accessible.StaticText; Accessible.name: text }

        // the first song, or the one song
        Item {
            id: lead
            readonly property var song: root.single ? root.shown : root.look === "top" ? root.list[0] ?? null : null
            readonly property int plays: root.one ? root.one.plays : song?.plays ?? 0
            visible: song !== null && root.plan.cover !== null
            y: root.plan.cover?.y ?? 0
            width: parent.width; height: root.plan.cover?.w ?? 0
            InkPicture { width: height; height: parent.height; inked: root.inked && root.gpu; name: lead.song?.title ?? ""; source: root.art(root.one?.album ? root.one : lead.song) }
            Column {
                x: root.plan.x; width: root.plan.w
                anchors { top: root.single ? parent.top : undefined; bottom: root.single ? undefined : parent.bottom; bottomMargin: root.plan.rings ? 20 : 0 }
                GamesLabel { id: title; host: root; strong: true; width: parent.width; maximumLineCount: 1; text: lead.song?.title ?? ""; font { pixelSize: root.plan.title; letterSpacing: -root.plan.title * 0.02; underline: open.containsMouse } Accessible.role: Accessible.Heading; Accessible.name: text }
                GamesLabel { visible: root.plan.artist; host: root; width: parent.width; maximumLineCount: 1; text: lead.song?.artist ?? ""; font.pixelSize: root.plan.meta }
                GamesLabel { visible: !root.single; host: root; strong: true; width: parent.width; maximumLineCount: 1; text: Songs.plays(lead.plays); font { pixelSize: root.plan.plays; letterSpacing: -root.plan.plays * 0.02 } }
            }
            Row {
                visible: root.single
                x: root.plan.x; anchors.bottom: parent.bottom
                spacing: Math.round(root.plan.plays * 0.16)
                GamesLabel { id: count; host: root; strong: true; wrapMode: Text.NoWrap; text: lead.plays; font { pixelSize: root.plan.plays; letterSpacing: -root.plan.plays * 0.04 } }
                GamesLabel { host: root; strong: true; wrapMode: Text.NoWrap; anchors.baseline: count.baseline; text: lead.plays === 1 ? qsTr("play") : qsTr("plays"); font.pixelSize: Math.max(root.plan.meta, Math.round(root.plan.plays * 0.42)) }
            }
            PanelAction { id: open; anchors.fill: parent; enabled: !root.still && !root.single && lead.visible; hoverEnabled: true; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; label: lead.song ? qsTr("%1 by %2, %3").arg(lead.song.title).arg(lead.song.artist).arg(Songs.plays(lead.plays)) : ""; onActivated: root.picked = lead.song }
        }
        Repeater {
            // a number, not the songs: the rows live on when a count changes, and the one with the keyboard keeps it
            model: root.look === "top" ? Math.max(0, Math.min(root.list.length - 1, root.plan.rows?.n ?? 0)) : root.look === "strip" ? Math.min(root.list.length, root.plan.items?.n ?? 0) : 0
            SongRow {
                required property int index
                host: root
                song: root.list[low ? index : index + 1] ?? { title: "", artist: "", album: "", plays: 0 }
                low: root.look === "strip"
                x: low ? (root.plan.items?.x ?? 0) + index * (root.plan.items?.w ?? 0) : 0
                y: low ? 0 : (root.plan.rows?.y ?? 0) + index * height
                width: low ? (root.plan.items?.w ?? 0) - 12 : root.width
                height: low ? root.height : root.plan.rows?.h ?? 0
                onPicked: root.picked = song
            }
        }
        Column {   // the strip's own words
            visible: root.look === "strip"
            width: root.plan.w
            anchors.verticalCenter: parent.verticalCenter
            GamesLabel { host: root; width: parent.width; maximumLineCount: 2; text: qsTr("Your songs %1").arg(root.when.label); font { pixelSize: root.plan.meta; weight: Font.Bold } }
            GamesLabel { host: root; strong: true; width: parent.width; maximumLineCount: 1; text: Songs.plays(Songs.sum(root.list)); font.pixelSize: root.plan.title }
        }
        Row {
            id: facts
            visible: root.single && root.plan.facts !== null
            y: root.plan.facts?.y ?? 0
            width: parent.width
            Repeater {
                model: root.one ? [{ t: qsTr("First heard"), v: Songs.heard(root.days, root.one, root.today, Rules.KEEP) }, { t: qsTr("Best day"), v: Songs.plays(root.one.best) },
                                      { t: qsTr("This week"), v: root.one.weeks[9] < 1 ? qsTr("not yet") : Songs.plays(root.one.weeks[9]) + (root.place > 0 && root.place < 4 && root.one.weeks[9] > 1 && facts.width > 420 ? qsTr(", no. %1").arg(root.place) : "") }] : []
                Column {
                    required property var modelData
                    width: facts.width / 3
                    GamesLabel { host: root; width: parent.width - 8; maximumLineCount: 1; text: parent.modelData.t; font.pixelSize: root.plan.meta }
                    GamesLabel { host: root; width: parent.width - 8; maximumLineCount: 1; text: parent.modelData.v; font { pixelSize: root.plan.meta; weight: Font.Bold } }
                }
            }
        }
        GamesLabel {
            visible: root.one?.plays === 0 && root.plan.chart !== null
            host: root
            y: root.plan.chart?.y ?? 0; width: parent.width; height: Math.max(0, parent.height - y)
            text: qsTr("New to you. It counts once you have heard half of it.")
            font.pixelSize: root.plan.meta
            Accessible.role: Accessible.StaticText
            Accessible.name: text
        }
        GamesLabel { visible: root.one?.plays > 0 && root.plan.chart !== null; host: root; anchors { left: parent.left; bottom: parent.bottom } text: qsTr("9 weeks ago"); font.pixelSize: root.plan.meta }
        GamesLabel { visible: root.one?.plays > 0 && root.plan.chart !== null; host: root; anchors { right: parent.right; bottom: parent.bottom } text: qsTr("This week"); font.pixelSize: root.plan.meta }
    }
}
