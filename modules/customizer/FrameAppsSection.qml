pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../../services/frame/AppSuit.js" as Suit

// FrameAppsSection — DESKTOP › WIDGETS: the widgets that go with an app when it has the screen to itself, and what one app does
// differently: where they are, and its set.
ColumnLayout {
    id: section
    Layout.fillWidth: true
    spacing: 8

    TacticalToggle {
        settingsRow: true
        label: qsTr("Show widgets that suit the app")
        settingPath: "frameWidgets.suit"
        checked: WindowMatch.suits
        onToggled: on => ShellState.set("hud", "frameWidgets.suit", on)
    }
    CustomizerNote {
        text: WindowMatch.suits ? qsTr("A music player on its own gets the cover and the lyrics while something plays; a terminal or a code editor gets your agents and the system load. Your clock stays, and your own widgets come back after.")
            : qsTr("Every app keeps the widgets you placed.")
    }

    CustomizerMore {
        id: more
        text: qsTr("Choose for one app")
        status: Object.keys(WindowMatch.apps).length ? qsTr("%1 CHOSEN").arg(Object.keys(WindowMatch.apps).length) : ""
        WindowFeedHold { when: section.visible && more.open }

        // the apps with a window open, and the ones something was chosen for
        readonly property var known: {
            const seen = {}
            for (const c of Hypr.clients || []) { const k = Suit.key(c?.class); if (k) seen[k] = c.class }
            for (const k in WindowMatch.apps) if (!seen[k]) seen[k] = k
            return Object.keys(seen).map(k => ({ v: k, t: AppCatalog.labelForEntry(AppCatalog.entryForClass(seen[k]), seen[k]) })).sort((a, b) => a.t.localeCompare(b.t))
        }
        property string picked: ""
        readonly property string app: known.some(a => a.v === picked) ? picked : known.length ? known[0].v : ""
        readonly property var choice: Suit.choice(app, WindowMatch.apps)

        CustomizerNote { visible: more.known.length === 0; text: qsTr("Open the app first, then choose it here.") }
        ChameleonSelect {
            visible: more.known.length > 0
            Layout.fillWidth: true
            Accessible.name: qsTr("App")
            model: more.known; textRole: "t"; valueRole: "v"
            currentIndex: more.known.findIndex(a => a.v === more.app)
            onActivated: index => more.picked = more.known[index].v
        }
        CustomizerPicker {
            // units-check: allow one app's part of the map of choices
            visible: more.app !== ""
            showLabel: true
            label: qsTr("Widgets with this app")
            options: [ { v: "auto", t: "LIKE ALL APPS" }, { v: "over", t: "OVER IT" }, { v: "beside", t: "BESIDE IT" }, { v: "none", t: "HIDDEN" } ]
            current: more.choice.room
            onChose: v => WindowMatch.choose(more.app, "room", v)
        }
        CustomizerNote {
            visible: more.app !== ""
            text: more.choice.room === "over" ? qsTr("It keeps the whole screen, and the widgets lie over it.")
                : more.choice.room === "beside" ? qsTr("It always leaves a strip for the widgets, also next to other windows.")
                : more.choice.room === "none" ? qsTr("No widgets while it fills the screen. The frame still takes its colours.")
                : qsTr("It does what you chose above for every window.")
        }
        CustomizerPicker {
            // units-check: allow one app's part of the map of choices
            visible: more.app !== "" && more.choice.room !== "none"
            showLabel: true
            label: qsTr("Which widgets")
            options: [ { v: "auto", t: "WHAT SUITS IT" }, { v: "own", t: "MY OWN" }, { v: "music", t: "MUSIC" }, { v: "work", t: "WORK" } ]
            current: more.choice.set
            onChose: v => WindowMatch.choose(more.app, "set", v)
        }
        CustomizerChoice {
            visible: more.choice.room !== "auto" || more.choice.set !== "auto"
            text: qsTr("FORGET THIS APP"); hint: qsTr("It goes back to what every app does")
            implicitWidth: Math.max(60, captionWidth + 14); implicitHeight: 24; Layout.fillWidth: false
            onPicked: { const a = more.app; WindowMatch.choose(a, "room", "auto"); WindowMatch.choose(a, "set", "auto") }
        }
    }
}
