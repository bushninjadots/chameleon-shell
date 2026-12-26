pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import qs.components
import "games"
import "../../services/games/LibraryRules.js" as Rules
import "../../services/theme/Contrast.js" as Contrast
import "../../services/widgets/ContinueLayout.js" as CL

// GamesWidget — Continue playing: your last game, large, and the next few beside it (GameLibrary). A click on any of them
// plays it, and its cover changes places with the first one in ink (GamesInk). While a game runs it counts the time and
// leads back to it. Three layouts: cover, picture (the game's wide picture) and strip (one low line).
Item {
    id: root
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null
    property var widgetData: ({})
    property var framePointer: null
    property string outputName: ""

    readonly property string style: ["cover", "picture", "strip"].includes(widgetData?.style) ? widgetData.style : "cover"
    readonly property string kind: ["pinned", "none"].includes(widgetData?.beside) ? widgetData.beside : "recent"
    readonly property bool gpu: widgetVisual ? widgetVisual.masks : false
    readonly property bool motionOn: widgetVisual ? widgetVisual.motionOn : !Theme.reducedMotion
    readonly property bool inked: gpu && motionOn && !InkLevel.plain
    readonly property bool contour: Boolean(widgetVisual?.contour)
    readonly property color contourColor: widgetVisual?.contourColor ?? Theme.base
    readonly property bool onPicture: style === "picture"
    readonly property color words: onPicture ? Theme.text : widgetInk.text
    readonly property bool canPlay: !WidgetLayoutService.editMode && GameLibrary.starting === ""

    // ── which games ──
    readonly property var lead: Rules.lead(GameLibrary.games, GameLibrary.starting, GameLibrary.runId)
    readonly property string leadId: lead ? lead.id : ""
    readonly property var nextIds: lead ? Rules.beside(GameLibrary.games, leadId, kind, GameLibrary.pins).map(g => g.id) : []
    readonly property var plan: CL.plan(style, width, height, nextIds.length, lead !== null && kind !== "none", Theme.sizeLg)
    readonly property var ids: lead ? [leadId].concat(nextIds.slice(0, plan.small.length)) : []
    property var spots: ({})                     // { game id: its rectangle }
    property var seated: []                      // the ids in that order
    readonly property var flying: ink.busy ? trip : []
    property var trip: []
    property var swapped: []                     // the two that changed places without ink
    property bool sliding: false                 // the shelf moves along when the games change, not while it is resized
    readonly property string order: ids.join("\n")
    onOrderChanged: Qt.callLater(seat)           // once, when the order and the plan have both settled
    onPlanChanged: Qt.callLater(seat)
    Component.onCompleted: { seat(); GameLibrary.freshen(15000) }
    function seat() {
        const was = spots, before = seated, next = {}, soft = order !== before.join("\n")
        ids.forEach((id, i) => { next[id] = i === 0 ? plan.big : plan.small[i - 1] })
        const swap = before.length > 0 && ids.length > 0 && before[0] !== ids[0]
        if (!soft) {
            if (ink.busy && ids.every(id => ["x", "y", "w", "h"].every(k => was[id] && was[id][k] === next[id][k]))) return
            ink.stop(); sliding = false; spots = next
            return
        }
        const flows = swap && inked && visible && Boolean(GameLibrary.byId(before[0]))
        swapped = []
        if (swap && !flows) swapped = [before[0], ids[0]]
        sliding = before.length > 0
        seated = ids; spots = next
        if (flows) {
            trip = [before[0], ids[0]]
            ink.send({ id: before[0], from: was[before[0]], into: next[before[0]] || null }, { id: ids[0], from: was[ids[0]] || null, into: next[ids[0]] })
        }
    }

    // ── playing ──
    property string over: ""                     // the small one pointed at: the words are about it
    property string refused: ""                  // the one that could not be started, while that is being said
    readonly property var subject: GameLibrary.byId(over) || GameLibrary.byId(say ? refused : failed ? asked : "") || lead
    onOverChanged: if (over && over !== refused) say = ""
    readonly property bool runs: !!subject && GameLibrary.runId === subject.id
    readonly property bool starts: !!subject && !runs && GameLibrary.starting === subject.id
    readonly property bool leadRuns: !!lead && GameLibrary.runId === leadId
    property string asked: ""                    // the one this widget started: what goes wrong with it is said here, for a while
    readonly property bool failed: asked !== "" && GameLibrary.starting === "" && GameLibrary.error !== ""
    onFailedChanged: if (failed) forget.restart()
    property string say: ""
    readonly property string fault: failed && subject?.id === asked ? GameLibrary.error : ""
    function play(id) {
        if (!canPlay || !GameLibrary.byId(id)) return
        if (GameLibrary.runId && GameLibrary.runId !== id) { say = qsTr("%1 is still running. Close it first.").arg(GameLibrary.current ? GameLibrary.current.name : qsTr("A game")); refused = id; hush.restart(); return }
        say = ""; asked = id; over = ""
        GameLibrary.play(id)
    }
    Timer { id: hush; interval: 5000; onTriggered: root.say = "" }
    Timer { id: forget; interval: 20000; onTriggered: if (root.failed) root.asked = "" }
    Connections {
        target: GameLibrary
        function onLaunched() { root.asked = "" }
        function onStartingChanged() { if (GameLibrary.starting && GameLibrary.starting !== root.asked) root.asked = "" }
    }
    SystemClock { id: today; precision: SystemClock.Hours; enabled: root.visible }

    // ── looking again: when it is pointed at, and now and then while a game downloads ──
    readonly property bool pointed: Boolean(framePointer?.hovered)
    onPointedChanged: if (pointed) GameLibrary.freshen(60000)
    Timer { interval: 30000; repeat: true; running: root.visible && root.ids.some(id => (GameLibrary.byId(id)?.progress ?? -1) >= 0); onTriggered: GameLibrary.freshen(20000) }

    readonly property string line: say ? say : fault ? "[!] " + fault : !subject ? (GameLibrary.checked ? qsTr("Games from Steam, Heroic, Lutris and Anker Launcher show up by themselves.") : "")
        : runs ? qsTr("Playing for %1").arg(GameLibrary.runTime) : starts ? qsTr("Starting") : subject.progress >= 0 ? qsTr("Downloading, %1 % done").arg(Math.round(subject.progress * 100))
        : subject.installed === false ? qsTr("Not fully installed yet") : Rules.ago(subject.last, today.date.getTime() / 1000)
    readonly property string line2: say || fault || !subject ? "" : starts ? qsTr("The first start can take a while") : [Rules.total(subject.secs), Rules.sourceWord(subject)].filter(Boolean).join(" · ")

    Repeater {
        model: ScriptModel { values: root.ids }
        GamesTile {
            required property string modelData
            host: root
            gameId: modelData
            big: modelData === root.leadId
        }
    }
    Rectangle {   // no game yet
        visible: !root.lead
        x: root.plan.big.x; y: root.plan.big.y; width: root.plan.big.w; height: root.plan.big.h
        radius: Theme.corner(6)
        color: Theme.elevated
        border { width: 1; color: Theme.hairline }
        LineIcon { visible: !root.onPicture; anchors.centerIn: parent; width: Math.round(Math.min(40, parent.width * 0.4)); height: width; name: "gamepad"; color: Theme.textSecondary }
    }
    GamesInk { id: ink; z: 1; anchors.fill: parent; host: root }
    Rectangle {   // the words stay readable on any picture
        visible: root.onPicture
        z: 2
        anchors.fill: parent
        radius: Theme.corner(6)
        gradient: Gradient {
            GradientStop { position: 0.08; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0) }
            GradientStop { position: 0.55; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72) }
            GradientStop { position: 1; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.94) }
        }
    }

    Column {
        id: about
        z: 4
        readonly property real block: height + (root.style === "cover" && root.plan.button.h > 0 ? 10 + root.plan.button.h : 0)
        x: root.plan.text.x
        y: Math.round(root.plan.at === "bottom" ? root.plan.base - height : root.plan.at === "top" ? root.plan.top : (root.height - block) / 2)
        width: root.plan.text.w
        spacing: Math.round(root.plan.text.meta * 0.22)
        GamesLabel {
            host: root; strong: true
            width: parent.width
            text: root.subject ? root.subject.name : GameLibrary.checked ? qsTr("No games yet") : qsTr("Looking for your games")
            maximumLineCount: root.plan.text.lines
            lineHeight: 0.95
            font { pixelSize: root.plan.text.px; letterSpacing: -root.plan.text.px * 0.02 }
            Accessible.role: Accessible.Heading
            Accessible.name: text
        }
        Row {
            visible: root.line !== ""
            spacing: 8
            Rectangle { id: dot; visible: root.runs && !root.say && !root.fault; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: width / 2; color: root.onPicture ? Theme.nominal : root.widgetInk.nominal }
            GamesLabel {
                host: root
                width: about.width - (dot.visible ? 16 : 0)
                text: root.line
                maximumLineCount: root.line2 ? 1 : 2
                color: root.fault && !root.say ? (root.onPicture ? Theme.warning : root.widgetInk.warning) : root.words
                font.pixelSize: root.plan.text.meta
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }
        GamesLabel {
            host: root
            visible: root.plan.text.second && root.line2 !== ""
            width: parent.width
            text: root.line2
            maximumLineCount: 1
            font.pixelSize: root.plan.text.meta
        }
    }

    Rectangle {
        id: go
        z: 4
        readonly property bool on: !root.lead ? GameLibrary.checked && !WidgetLayoutService.editMode : root.canPlay && (root.lead.installed !== false || root.leadRuns)
        readonly property bool narrow: root.plan.button.w > 0 && root.plan.button.w < 60
        readonly property bool icon: on && root.lead !== null && !root.leadRuns
        readonly property color paper: on ? (act.containsMouse ? Qt.alpha(root.words, 0.86) : root.words) : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72)
        readonly property color type: {
            if (!on) return Theme.text
            const c = Contrast.floorColor(root.onPicture ? Theme.base : root.contourColor, [root.words], 4.5)
            return Qt.rgba(c.r, c.g, c.b, 1)
        }
        visible: height > 0 && (root.lead !== null || GameLibrary.checked)
        x: root.plan.button.x
        y: root.style !== "cover" ? root.plan.button.y : root.plan.at === "top" ? Math.min(about.y + about.height + 10, root.plan.base - height) : about.y + about.height + 10
        width: root.plan.button.w || Math.max(112, label.width + 40); height: root.plan.button.h
        radius: Theme.corner(6)
        color: paper
        border { width: on ? 0 : 1; color: Theme.hairline }
        Row {
            id: label
            anchors.centerIn: parent
            spacing: 8
            LineIcon { visible: go.icon || go.narrow; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; name: "play"; color: go.type; fill: go.type }
            Text {
                visible: !go.narrow
                textFormat: Text.PlainText
                text: !root.lead ? qsTr("ADD A FOLDER") : root.leadRuns ? qsTr("GO TO GAME") : GameLibrary.starting === root.leadId ? qsTr("STARTING")
                    : root.lead.progress >= 0 && !go.on ? Math.round(root.lead.progress * 100) + " %" : qsTr("PLAY")
                color: go.type
                font { family: Theme.font; pixelSize: Theme.sizeLg; weight: Font.Bold; features: Theme.fontFeatures }
            }
        }
        PanelAction {
            id: act
            anchors.fill: parent
            enabled: go.on
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            label: !root.lead ? qsTr("Add a folder of games") : root.leadRuns ? qsTr("Go to %1").arg(root.lead.name) : qsTr("Play %1").arg(root.lead.name)
            onActivated: { if (root.lead) root.play(root.leadId); else { Ui.settingsTab = "panels/games"; Ui.settingsOpen = true } }
        }
    }
    Rectangle {
        id: all
        z: 3
        readonly property var place: root.plan.all
        visible: place !== null && root.lead !== null
        x: place?.x ?? 0; y: place?.y ?? 0; width: place?.w ?? 0; height: place?.h ?? 0
        radius: Theme.corner(6)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, allAct.containsMouse ? 0.92 : 0.66)
        border { width: 1; color: Theme.hairline }
        Text {
            anchors { fill: parent; margins: 4 }
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            text: all.width < 46 ? qsTr("All") : qsTr("All games")
            color: Theme.text
            font { family: Theme.font; pixelSize: Theme.sizeMd; weight: Font.Bold; features: Theme.fontFeatures }
        }
        PanelAction { id: allAct; anchors.fill: parent; enabled: !WidgetLayoutService.editMode; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: qsTr("All games"); onActivated: GameLibrary.openPanel(root.outputName) }
    }
}
