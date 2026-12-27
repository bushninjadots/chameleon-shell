pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import qs.components
import "games"
import "week"
import "../../services/week/WeekRules.js" as Rules
import "../../services/widgets/WeekLayout.js" as WL

// WeekWidget — Your week: how long you played and listened, day by day (WeekService). One dot is ten minutes (more only when
// the widget is small): games stand above the days, music hangs below. The arrows look back; pointing at a day reads that day.
// Three layouts: days, cover (the most played game and the artists heard most) and strip (one low line).
Item {
    id: root
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null
    property var widgetData: ({})
    property var framePointer: null
    property color accentPrimary: Theme.prismPrimary

    readonly property string style: ["days", "cover", "strip"].includes(widgetData?.style) ? widgetData.style : "days"
    readonly property bool games: widgetData?.count !== "music"
    readonly property bool music: widgetData?.count !== "games"
    readonly property bool motionOn: widgetVisual ? widgetVisual.motionOn : !Theme.reducedMotion
    readonly property bool inked: motionOn && !InkLevel.plain
    readonly property bool contour: Boolean(widgetVisual?.contour)
    readonly property color contourColor: widgetVisual?.contourColor ?? Theme.base
    readonly property bool onPicture: false                          // GamesLabel: these words are on the wallpaper
    readonly property color words: widgetInk.text
    readonly property bool plainTone: widgetData?.tone === "mono"
    readonly property bool alike: plainTone || Math.hypot(accentPrimary.r - words.r, accentPrimary.g - words.g, accentPrimary.b - words.b) < 0.3      // on some wallpapers the accent ends up as the colour of the words
    readonly property var tones: [plainTone ? words : accentPrimary, alike ? Qt.alpha(words, 0.62) : words, Qt.alpha(words, alike ? 0.36 : 0.5)]
    readonly property bool still: WidgetLayoutService.editMode

    // ── which days ──
    SystemClock { id: clock; precision: SystemClock.Minutes; enabled: root.visible }      // by the hour, a computer that slept past midnight would show yesterday for up to an hour
    readonly property string todayKey: Rules.key(clock.date)
    readonly property var today: { const p = todayKey.split("-"); return new Date(+p[0], +p[1] - 1, +p[2], 12) }
    readonly property int todayIndex: back === 0 ? Rules.dayIndex(today) : -1
    property int back: 0                         // weeks before this one
    property int over: -1                        // the day pointed at
    readonly property int most: Rules.weeksBack(WeekService.days, today)
    readonly property var keys: Rules.keys(today, back)
    readonly property var week: Rules.total(WeekService.days, keys)
    readonly property var before: Rules.total(WeekService.days, Rules.keys(today, back + 1))
    readonly property var part: over >= 0 ? Rules.total(WeekService.days, [keys[over]]) : week
    readonly property bool empty: most === 0 && week.game + week.music < 60
    readonly property bool asMusic: !games || (style === "cover" && music && part.game < 60 && part.music >= 60)       // what the big words are about: a week without games has a most played artist
    readonly property real main: asMusic ? part.music : part.game
    readonly property string of_: asMusic ? qsTr("of music") : qsTr("of games")
    onTodayKeyChanged: { back = 0; over = -1 }
    onMostChanged: if (back > most) back = most
    function look(by) { const to = Math.max(0, Math.min(most, back + by)); if (to !== back) { over = -1; back = to } }
    readonly property bool pointed: Boolean(framePointer?.hovered)
    Timer { interval: 30000; running: root.back > 0 && !root.pointed; onTriggered: root.look(-root.back) }      // left alone it shows this week again

    // ── the list ──
    readonly property var lines: {
        const out = [], rank = id => Math.min(2, week.games.findIndex(g => g.id === id))
        if (games) part.games.slice(0, music ? 2 : 5).forEach(g => out.push({ tone: rank(g.id), name: g.name, time: Rules.time(g.secs) }))
        if (!games) part.artists.slice(0, 5).forEach(a => out.push({ tone: 3, name: a.name, time: Rules.time(a.secs) }))
        else if (music && part.music >= 60) { out.push({ tone: 3, name: qsTr("Music"), time: Rules.time(part.music) }); if (part.artists.length) out.push({ tone: -1, name: qsTr("most by %1").arg(part.artists[0].name), time: "" }) }
        return out
    }
    readonly property var leader: asMusic ? part.artists[0] ?? null : part.games[0] ?? null
    readonly property var game: !asMusic && leader ? GameLibrary.byId(leader.id) || { id: leader.id, name: leader.name, cover: "", hero: "", shots: [] } : null
    readonly property var artists: !music ? [] : asMusic ? part.artists.slice(1, 6) : part.artists.slice(0, 5)
    readonly property var plan: WL.plan(style, width, height, { meta: Theme.sizeLg, rows: style === "strip" ? (leader ? 1 : 0) : music && games ? 4 : 5, square: asMusic, artists: artists.length })
    readonly property var box: plan.chart
    readonly property var grid: WL.measure(box || { x: 0, y: 0, w: 300, h: 200 }, games ? Math.max(1, Rules.peak(WeekService.days, "g")) : 0, music ? Math.max(1, Rules.peak(WeekService.days, "m")) : 0, plan.meta)
    readonly property var points: {
        if (!box) return []
        const rank = {}; week.games.forEach((g, i) => rank[g.id] = i)
        return WL.dots(grid, keys.map(k => { const d = Rules.total(WeekService.days, [k]); return { games: d.games.map(g => ({ rank: rank[g.id], secs: g.secs })).sort((a, b) => a.rank - b.rank), music: d.music } }))
    }
    property string shown: ""
    readonly property string scene: [keys[0], style, games, music].join(" ")
    onPointsChanged: settle.restart()
    Timer { id: settle; interval: 0; onTriggered: root.lay() }      // several things change at once
    function lay() { const s = scene; field.show(points, s !== shown); shown = s }      // ink between weeks; a resize only moves them

    // ── words ──
    property string say: ""                      // why a click started nothing
    Timer { id: hush; interval: 5000; onTriggered: root.say = "" }
    function start(id) {
        if (!GameLibrary.runId || GameLibrary.runId === id) { say = ""; GameLibrary.play(id); return }
        say = qsTr("%1 is still running. Close it first.").arg(GameLibrary.current ? GameLibrary.current.name : qsTr("A game")); hush.restart()
    }
    readonly property string brief: WeekService.error ? "[!] " + WeekService.error : empty ? qsTr("Counting from today.") : style === "cover" ? (leader ? Rules.time(leader.secs) : "") : of_
    readonly property string full: WeekService.error ? brief : empty ? qsTr("Counting from today. This fills up as you play and listen.")
        : style === "cover" ? (leader ? qsTr("%1 of %2 %3").arg(Rules.time(leader.secs)).arg(Rules.time(main)).arg(of_) : "")
        : style === "strip" && games && music ? qsTr("of games, %1 of music").arg(Rules.time(part.music))
        : over >= 0 ? of_ : [of_, Rules.versus(main, asMusic ? before.music : before.game, back)].filter(Boolean).join(", ")
    readonly property string sub: say ? say : subWide.advanceWidth > (plan.sub > 1 ? plan.sub * 0.85 : 1) * plan.text.w ? brief : full      // no sentence is cut in half
    TextMetrics { id: subWide; text: root.full; font { family: Theme.font; weight: Font.Medium; pixelSize: root.plan.meta } }
    readonly property string title: leader ? leader.name : empty ? qsTr("Nothing yet") : asMusic ? qsTr("No music") : qsTr("No games")
    readonly property real squeeze: Math.max(0.6, Math.min(1, (plan.text.w - 2) / Math.max(1, titleWide.advanceWidth)))
    TextMetrics { id: titleWide; text: root.title; font { family: Theme.fontDisplay; weight: Font.ExtraBold; pixelSize: root.plan.num; letterSpacing: -root.plan.num * 0.03 } }

    WeekDots { id: field; anchors.fill: parent; host: root; inked: root.inked; visible: root.box !== null }
    Repeater {
        model: root.box ? 7 : 0
        Item {
            id: day
            required property int index
            readonly property bool now: index === root.todayIndex
            x: root.grid.x + index * root.grid.col + 1; width: root.grid.col - 2
            y: root.grid.y0 - root.grid.up * root.grid.z - 4; height: (root.grid.up + root.grid.down) * root.grid.z + root.grid.axis + 8
            Rectangle { anchors.fill: parent; z: -1; radius: Theme.corner(6); color: root.words; opacity: root.over === day.index ? 0.11 : 0 }
            GamesLabel {
                id: name
                host: root
                y: root.grid.y0 - day.y + (root.grid.axis - height) / 2
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                maximumLineCount: 1; wrapMode: Text.NoWrap; elide: Text.ElideNone
                text: root.grid.short ? Rules.DAYS[day.index].charAt(0) : Rules.DAYS[day.index].slice(0, 3)
                font { pixelSize: root.grid.px; weight: day.now ? Font.ExtraBold : Font.Medium }
            }
            Rectangle { visible: day.now; anchors.horizontalCenter: parent.horizontalCenter; y: name.y + name.height; width: 14; height: 2; color: root.words }
            HoverHandler {
                enabled: !root.still
                onHoveredChanged: { if (hovered) root.over = day.index; else if (root.over === day.index) root.over = -1 }
            }
            Accessible.role: Accessible.StaticText
            Accessible.name: {
                const d = Rules.total(WeekService.days, [root.keys[day.index]])
                return Rules.DAYS[day.index] + ": " + [root.games ? qsTr("%1 of games").arg(Rules.time(d.game)) : "", root.music ? qsTr("%1 of music").arg(Rules.time(d.music)) : ""].filter(Boolean).join(", ")
            }
        }
    }
    Repeater {   // which dots are which, on the chart itself
        model: root.box ? [{ on: root.games, icon: "gamepad", text: qsTr("Games") }, { on: root.music, icon: "note", text: qsTr("Music") }] : []
        Row {
            required property var modelData
            required property int index
            visible: modelData.on
            x: root.grid.left
            y: index === 0 ? root.grid.y0 - height - 2 : root.grid.y0 + root.grid.axis + 2
            spacing: 6
            LineIcon { width: Math.round(root.plan.meta * 1.3); height: width; name: modelData.icon; color: root.words; anchors.verticalCenter: parent.verticalCenter }
            GamesLabel { visible: root.grid.words; host: root; text: modelData.text; font { pixelSize: root.grid.px; weight: Font.Bold } anchors.verticalCenter: parent.verticalCenter }
        }
    }

    GamesPicture {
        id: cover
        visible: root.plan.picture !== null && root.game !== null
        x: root.plan.picture?.x ?? 0; y: root.plan.picture?.y ?? 0; width: root.plan.picture?.w ?? 0; height: root.plan.picture?.h ?? 0
        game: root.game
        readonly property bool usable: !root.still && root.game !== null && GameLibrary.byId(root.game.id)?.installed === true && GameLibrary.starting === ""
        Rectangle { anchors.fill: parent; color: Theme.text; opacity: play.containsMouse ? 0.1 : 0 }
    }
    PanelAction {
        id: play
        anchors.fill: cover
        visible: cover.visible
        enabled: cover.usable
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        label: root.game ? (GameLibrary.runId === root.game.id ? qsTr("Go to %1") : qsTr("Play %1")).arg(root.game.name) : ""
        onActivated: root.start(root.game.id)
    }
    WeekArtist {
        visible: root.plan.picture !== null && !cover.visible && (root.asMusic || root.style === "cover")
        x: root.plan.picture?.x ?? 0; y: root.plan.picture?.y ?? 0; width: root.plan.picture?.w ?? 0; height: root.plan.picture?.h ?? 0
        radius: Theme.corner(6)
        artist: root.asMusic ? root.leader : null
        LineIcon { visible: root.leader === null; anchors.centerIn: parent; width: Math.round(parent.width * 0.3); height: width; name: root.games ? "gamepad" : "note"; color: Theme.text; opacity: 0.5 }
    }

    Item {
        x: root.plan.text.x; y: root.plan.text.y; width: root.plan.text.w
        Row {
            id: head
            height: root.plan.head
            spacing: 2
            x: root.most > 0 ? -7 : 0            // the arrow itself starts where the words do
            Repeater {                           // before the words: they stay under the pointer when the words get longer
                model: root.most > 0 ? [1, -1] : []
                Item {
                    id: arrow
                    required property int modelData
                    readonly property bool can: !root.still && (modelData > 0 ? root.back < root.most : root.back > 0)
                    width: 28; height: 28
                    opacity: can || root.still ? 1 : 0.35
                    Rectangle { anchors.fill: parent; radius: Theme.corner(6); color: root.words; opacity: press.containsMouse ? 0.16 : 0 }
                    LineIcon { anchors.centerIn: parent; width: 14; height: 14; name: "chevron"; rotation: arrow.modelData > 0 ? 90 : -90; color: root.words }
                    PanelAction { id: press; anchors.fill: parent; enabled: arrow.can; hoverEnabled: true; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; label: arrow.modelData > 0 ? qsTr("Earlier week") : qsTr("Later week"); onActivated: root.look(arrow.modelData) }
                }
            }
            GamesLabel { host: root; height: parent.height; verticalAlignment: Text.AlignVCenter; wrapMode: Text.NoWrap; text: root.over >= 0 ? Rules.DAYS[root.over] : Rules.label(root.today, root.back); font { pixelSize: Math.min(root.plan.meta, 20); weight: Font.Bold } leftPadding: root.most > 0 ? 4 : 0 }
        }
        GamesLabel {
            id: big
            readonly property bool named: root.style === "cover"
            readonly property int px: Math.floor(root.plan.num * (named ? root.squeeze : 1))
            readonly property int unitPx: Math.round(px * 0.5)
            readonly property int m: Rules.minutes(root.main)
            host: root; strong: true
            y: root.plan.head
            width: parent.width
            maximumLineCount: 1; wrapMode: Text.NoWrap
            textFormat: named ? Text.PlainText : Text.RichText      // the time is numbers only, never outside text
            function unit(t) { return "<span style=\"font-size:" + unitPx + "px\">" + t + "</span>" }
            text: named ? root.title : m < 60 ? m + unit(" min") : Math.floor(m / 60) + unit(" h ") + (m % 60 ? m % 60 + unit(" min") : "")
            font { pixelSize: px; letterSpacing: -px * 0.03 }
            Accessible.role: Accessible.Heading
            Accessible.name: named ? root.title : Rules.time(root.main)
        }
        GamesLabel {
            host: root
            visible: root.plan.second
            y: root.plan.head + (big.named ? big.px * WL.NAME : root.plan.num * 1.15) + (root.style === "strip" ? 0 : 2)
            width: parent.width
            text: root.sub
            maximumLineCount: root.plan.sub
            color: WeekService.error ? root.widgetInk.warning : root.words
            font.pixelSize: root.plan.meta
            Accessible.role: Accessible.StaticText
            Accessible.name: text
        }
    }

    Column {
        visible: root.plan.list !== null && !root.empty
        x: root.plan.list?.x ?? 0; width: root.plan.list?.w ?? 0
        y: root.plan.list ? root.plan.list.y + (root.plan.list.n - rows.count) * root.plan.list.row : 0
        Repeater {
            id: rows
            model: root.lines.slice(0, root.plan.list?.n ?? 0)
            Item {
                id: line
                required property var modelData
                width: parent.width; height: root.plan.list?.row ?? 0
                Rectangle {
                    visible: line.modelData.tone >= 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10; height: 10; radius: width / 2
                    color: line.modelData.tone === 3 ? "transparent" : root.tones[Math.max(0, line.modelData.tone)] ?? root.words
                    border { width: line.modelData.tone === 3 ? 2 : 0; color: root.words }
                }
                GamesLabel { host: root; x: 20; width: parent.width - 20 - (time.width ? time.width + 10 : 0); height: parent.height; verticalAlignment: Text.AlignVCenter; maximumLineCount: 1; text: line.modelData.name; font.pixelSize: root.plan.meta }
                GamesLabel { id: time; host: root; anchors.right: parent.right; height: parent.height; verticalAlignment: Text.AlignVCenter; wrapMode: Text.NoWrap; text: line.modelData.time; font { pixelSize: root.plan.meta; weight: Font.Bold } }
            }
        }
    }

    Column {
        id: heard
        readonly property var spot: root.plan.artists
        visible: spot !== null
        x: spot?.x ?? 0; y: spot?.y ?? 0; width: spot?.w ?? 0
        spacing: 8
        GamesLabel { visible: heard.spot?.title ?? false; host: root; height: root.plan.meta * 1.35 - 4; text: root.asMusic ? qsTr("And then") : qsTr("Heard most"); font.pixelSize: root.plan.meta }
        Repeater {
            model: root.artists.slice(0, heard.spot?.n ?? 0)
            Item {
                id: who
                required property var modelData
                width: parent.width; height: heard.spot?.size ?? 0
                WeekArtist { width: parent.height; height: width; radius: width / 2; artist: who.modelData }
                Column {
                    anchors { left: parent.left; leftMargin: parent.height + 10; right: parent.right; verticalCenter: parent.verticalCenter }
                    GamesLabel { host: root; width: parent.width; maximumLineCount: 1; text: who.modelData.name; font { pixelSize: root.plan.meta; weight: Font.Bold } }
                    GamesLabel { host: root; width: parent.width; maximumLineCount: 1; text: Rules.time(who.modelData.secs); font.pixelSize: root.plan.meta }
                }
            }
        }
    }
    Column {   // the strip: whose picture that is
        visible: root.style === "strip" && root.plan.name !== null && root.leader !== null
        x: root.plan.name?.x ?? 0; width: root.plan.name?.w ?? 0
        anchors.verticalCenter: parent.verticalCenter
        GamesLabel { host: root; width: parent.width; maximumLineCount: 2; text: root.leader?.name ?? ""; font { pixelSize: root.plan.meta; weight: Font.Bold } }
        GamesLabel { host: root; width: parent.width; maximumLineCount: 1; text: Rules.time(root.leader?.secs ?? 0); font.pixelSize: root.plan.meta }
    }
}
