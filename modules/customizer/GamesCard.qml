pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.components
import "../../services/games/LibraryRules.js" as Rules
import "../../services/state/StateHelpers.js" as StateHelpers

// GamesCard — PANELS › GAMES: the gamepad on the bar, what was found where, and the folders your games are in.
CustomizerCard {
    id: card
    title: qsTr("Games")
    searchWords: "steam heroic lutris faugus anker folder launcher gamepad play library wine umu"
    badge: GameLibrary.games.length ? qsTr("%1 FOUND").arg(GameLibrary.games.length) : GameLibrary.checked ? qsTr("NONE FOUND") : ""
    description: qsTr("The gamepad on the bar opens your games. Steam, Heroic, Lutris, Faugus and Anker Launcher games are found on their own.")
    readonly property bool onBar: StateHelpers.gamesOnBar(ShellState.layout)
    readonly property string home: Quickshell.env("HOME") || ""
    function short(p) { return home && p.startsWith(home + "/") ? "~" + p.slice(home.length) : p }
    readonly property string counts: {
        const n = {}
        for (const g of GameLibrary.games) n[g.source] = (n[g.source] || 0) + 1
        return Object.keys(n).map(k => k === "App" ? (n[k] === 1 ? qsTr("1 installed app") : qsTr("%1 installed apps").arg(n[k])) : k === "Folder" ? qsTr("%1 from folders").arg(n[k]) : qsTr("%1 from %2").arg(n[k]).arg(k)).join(" · ")
    }
    UsersDemand { service: GameLibrary; active: card.visible }

    TacticalToggle {
        settingsRow: true
        label: ShellState.layout.barStyle === "faultline" ? qsTr("Gamepad on the bar") : qsTr("Gamepad on the bar, beside the clock")
        checked: card.onBar
        onToggled: on => ShellState.editLayout(L => on ? StateHelpers.putGamesOnBar(L) : StateHelpers.takeGamesOffBar(L))
    }
    CustomizerNote { visible: !card.onBar && (GameLibrary.cfg.away === true); text: qsTr("This look has its own bar with no place for the gamepad. It comes back with the next look that has one.") }
    CustomizerNote { visible: card.counts !== ""; text: card.counts }

    CustomizerLabel { text: qsTr("Folders with games"); font.pixelSize: Theme.sizeRead }
    CustomizerNote { text: qsTr("Every folder inside them is one game, such as the ready-to-play ones from Anker Games. Folders called Games or Anker Games are found on their own; add any other here.") }
    Flow {
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: GameLibrary.folders
            CustomizerChoice {
                required property string modelData
                text: card.short(modelData) + "  ×"; hint: qsTr("Stop looking in %1. Nothing in it is deleted.").arg(card.short(modelData))
                implicitWidth: Math.min(card.width - 40, Math.max(60, captionWidth + 14)); implicitHeight: 24; Layout.fillWidth: false
                onPicked: GameLibrary.removeFolder(modelData)
            }
        }
        CustomizerChoice {
            text: picker.running ? qsTr("CHOOSING") : qsTr("+ ADD A FOLDER"); hint: qsTr("Choose the folder your games are in")
            implicitWidth: Math.max(60, captionWidth + 14); implicitHeight: 24; Layout.fillWidth: false
            onPicked: if (!picker.running) { card.fault = ""; picker.running = true }
        }
    }
    CustomizerNote {
        readonly property var more: GameLibrary.autoFolders.filter(f => !GameLibrary.folders.includes(f))
        visible: more.length > 0
        text: qsTr("Found on their own: %1").arg(more.map(card.short).join(", "))
    }
    property string fault: ""
    CustomizerNote { visible: card.fault !== ""; text: "[!] " + card.fault; color: Theme.warning }
    CustomizerNote {
        visible: GameLibrary.checked
        text: GameLibrary.runner === "umu-run" ? qsTr("Windows games in these folders start with umu (Proton).")
            : GameLibrary.runner === "wine" ? qsTr("Windows games in these folders start with Wine. If one does not run well, install umu-launcher: it runs them with Proton, like Steam.")
            : qsTr("Windows games in these folders need umu-launcher or Wine, and neither is installed. Steam games are not affected.")
    }
    Process {
        id: picker
        command: [Quickshell.shellDir + "/tools/pick-image.sh", "dir", card.home + "/Games", qsTr("Choose the folder your games are in")]
        stdout: StdioCollector { id: picked }
        onExited: code => {
            if (code === 3) card.fault = qsTr("No folder picker is installed. Install zenity or kdialog.")
            else if (code === 0 && picked.text.trim()) GameLibrary.addFolder(picked.text.replace(/\n+$/, ""))
        }
    }
}
