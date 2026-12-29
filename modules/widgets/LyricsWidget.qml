pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import qs.services
import qs.components
import "lyrics"
import "../../services/media/LyricsParse.js" as LP
import "../../services/theme/Contrast.js" as Contrast

// LyricsWidget — the words of the song that plays, in time with it (LyricsService), in three layouts: sheet (the whole song
// scrolls by), line (only the line being sung) and poster (that line as big as the widget). It fades away while nothing
// plays, two minutes into a pause, and shortly after saying that a song has no lyrics. Straight on a wallpaper the words are light
// over a soft dark shade in their own shape (TextShade), or dark on a calm bright one; without a GPU a mixed one gives them a hard outline.
Item {
    id: root
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null
    property var widgetData: ({})
    property var framePointer: null
    property color accentPrimary: Theme.prismPrimary
    property bool isFrameless: false
    property string edge: ""             // the screen frame's edge it hangs from: then the frame is its ground

    readonly property string style: ["sheet", "line", "poster"].includes(widgetData?.style) ? widgetData.style : "sheet"
    readonly property bool named: widgetData?.songName !== "hide"
    readonly property bool gpu: widgetVisual ? widgetVisual.masks : false
    readonly property bool motionOn: widgetVisual ? widgetVisual.motionOn : !Theme.reducedMotion
    readonly property bool inked: gpu && motionOn && !InkLevel.plain
    readonly property bool mixed: Boolean(widgetVisual?.contour)
    // light words straight on a wallpaper always get the shade (on a dark one it does not show); dark ones only where it is mixed, and turn light
    readonly property bool shaded: gpu && isFrameless && edge === "" && (mixed || Contrast.luminance(widgetInk.text) > 0.18)
    readonly property bool contour: mixed && !shaded
    readonly property QtObject ink: shaded ? bright : widgetInk        // what everything in here is written in
    readonly property color accent: shaded ? bright.adapt(accentPrimary) : accentPrimary
    QtObject {
        id: bright
        readonly property bool dark: Contrast.luminance(Theme.text) >= Contrast.luminance(Theme.base)      // a dark theme: its ink is the light one
        readonly property color ground: dark ? Theme.base : Theme.text
        readonly property color text: dark ? Theme.text : Theme.base
        readonly property color textSecondary: adapt(Qt.rgba(text.r, text.g, text.b, Math.max(0.8, Theme.secondaryAlpha)))
        readonly property color signal: adapt(Theme.signal)
        function adapt(c) { const v = Contrast.widgetInk(c, ground); return Qt.rgba(v.r, v.g, v.b, v.a) }
    }
    readonly property color contourColor: widgetVisual?.contourColor ?? Theme.base

    readonly property bool sample: WidgetLayoutService.editMode && !timed && !untimed      // something to look at while it is placed
    readonly property bool timed: MprisService.hasPlayer && LyricsService.synced.length > 0
    readonly property bool untimed: MprisService.hasPlayer && !timed && LyricsService.plain.some(l => String(l).trim() !== "")
    readonly property bool sheetUp: style === "sheet" || untimed                          // words without times are for scrolling
    readonly property var steps: sample ? [qsTr("The words of your song"), qsTr("appear here"), qsTr("line by line")].map((text, i) => ({ t: i, text: text, from: i }))
        : timed ? LP.steps(LyricsService.synced, MprisService.length, 4) : []
    property int at: -1                 // the step that is shown
    property real part: 0               // how far the step being sung has run, 0..1

    readonly property string note: sample || timed ? "" : untimed ? qsTr("These words have no timing: scroll them yourself")
        : MprisService.live ? qsTr("Live radio has no lyrics") : !MprisService.online ? qsTr("Online lyrics are turned off in Privacy")
        : LyricsService.failed ? qsTr("The lyrics library can't be reached. Trying again soon.")
        : LyricsService.none ? qsTr("No lyrics found for this song") : qsTr("Looking for the lyrics…")
    readonly property bool wordless: !sample && !timed && !untimed
    property bool noteOver: false       // a note is up for a few seconds, then the words have its place
    property bool rested: false
    readonly property bool dormant: !MprisService.hasPlayer || rested || (wordless && noteOver)

    UsersDemand { service: LyricsService; active: root.visible }
    UsersDemand { service: MprisService; active: root.visible }
    onNoteChanged: { noteOver = false; if (note) noteTimer.restart() }
    Component.onCompleted: { if (note) noteTimer.restart(); tick() }
    Connections {
        target: LyricsService
        function onKeyChanged() { root.noteOver = false; if (root.note) noteTimer.restart() }
        function onNudgeChanged() { root.tick() }
    }
    Connections { target: MprisService; function onPositionChanged() { root.tick() } }
    Timer { id: noteTimer; interval: 8000; onTriggered: root.noteOver = true }
    readonly property bool playing: MprisService.playing
    onPlayingChanged: rested = false
    Timer { interval: 120000; running: root.visible && !root.playing && MprisService.hasPlayer; onTriggered: root.rested = true }
    Timer { interval: 100; repeat: true; running: root.visible && root.timed && root.playing && !root.sample; onTriggered: root.tick() }

    // a line is up a little before it is sung: in ink it needs that long to form
    onStepsChanged: { at = -1; tick() }
    onStyleChanged: tick()
    function tick() {
        if (sample) { at = 1; part = 0.4; return }
        if (!timed) return
        const p = LyricsService.now()
        at = LP.lineAt(steps, p + (!sheetUp && inked ? 0.42 : LyricsService.lead))
        part = LP.through(steps, LP.lineAt(steps, p), p, MprisService.length)
    }
    function playFrom(i) {
        const s = steps[i]
        if (!s || sample || !MprisService.canSeek) return
        MprisService.seekTo(LyricsService.playFrom(s.t))
        tick()
    }

    Loader {
        active: root.shaded
        sourceComponent: TextShade { target: words; shade: bright.ground; ink: bright.text; strength: 0.85; reach: 15; lift: 5.5 }
    }
    Item {
        id: words
        readonly property int room: root.sheetUp ? 0 : 44          // the ink flies past the edges: its shade goes along
        anchors { fill: parent; margins: -room }
        Item {
            anchors { fill: parent; margins: words.room }
            Item {
                id: head
                visible: root.named || root.wordless
                width: parent.width
                height: visible ? 32 : 0
                readonly property real spare: width - 40 - (nudge.visible ? (root.style === "line" ? 2 : 1) * (nudge.width + 8) : 0)
                Row {
                    x: root.style === "line" ? Math.round((parent.width - width) / 2) : 0
                    spacing: 8
                    ClippingRectangle {
                        width: 30; height: 30; radius: Theme.corner(6)
                        color: Qt.rgba(root.ink.text.r, root.ink.text.g, root.ink.text.b, 0.12)
                        LineIcon { anchors.centerIn: parent; visible: art.status !== Image.Ready; width: 14; height: 14; name: "record"; color: root.ink.textSecondary }
                        Image { id: art; anchors.fill: parent; source: MprisService.hasPlayer ? MprisService.artUrl : ""; sourceSize: Qt.size(96, 96); asynchronous: true; fillMode: Image.PreserveAspectCrop }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        LyricsLabel { host: root; text: root.sample ? qsTr("Song title") : MprisService.title; width: Math.min(implicitWidth, Math.max(0, head.spare)); font.weight: Font.Bold }
                        LyricsLabel { host: root; visible: text !== ""; text: root.sample ? qsTr("Artist") : MprisService.artist; width: Math.min(implicitWidth, Math.max(0, head.spare)); color: root.ink.textSecondary }
                    }
                }
            }
            LyricsNudge {
                id: nudge
                z: 2
                host: root
                anchors { right: parent.right; top: parent.top }
                visible: root.timed && !WidgetLayoutService.editMode && (Boolean(root.framePointer?.hovered) || nudge.focused)
            }
            LyricsLabel {
                id: said
                host: root
                visible: opacity > 0
                opacity: text !== "" && !(root.untimed && root.noteOver) ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.animMs(320) } }
                text: root.note
                width: parent.width
                horizontalAlignment: root.style === "line" ? Text.AlignHCenter : Text.AlignLeft
                wrapMode: Text.Wrap
                y: root.wordless ? head.height + 6 : root.height - height
            }
            Item {
                id: box
                visible: !root.wordless
                anchors { left: parent.left; right: parent.right; top: head.bottom; topMargin: head.visible ? 6 : 0; bottom: parent.bottom; bottomMargin: root.untimed ? (said.visible ? said.height + 6 : 0) : 8 }
                Loader {
                    anchors.fill: parent
                    active: root.sheetUp && !root.wordless
                    sourceComponent: LyricsSheet { host: root }
                }
                Loader {
                    anchors.fill: parent
                    active: !root.sheetUp && !root.wordless
                    sourceComponent: LyricsBig { host: root }
                }
            }
        }
    }
    Rectangle {      // how long this line lasts
        visible: root.timed || root.sample
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 2; radius: height / 2
        color: Qt.rgba(root.ink.text.r, root.ink.text.g, root.ink.text.b, 0.22)
        Accessible.ignored: true
        Rectangle {
            width: parent.width; height: parent.height; radius: height / 2
            color: root.accent
            transform: Scale { xScale: root.part }
        }
    }
}
