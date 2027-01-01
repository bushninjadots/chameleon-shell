pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs.services
import qs.components

CustomizerCard {
    id: root
    title: qsTr("Context profile")
    badge: ContextProfile.current.toUpperCase()
    searchWords: "gaming battery focus presentation music coding polling power profile games steam full screen pause"
    description: qsTr("The shell can work lighter or quieter depending on what you do. Auto picks for you. Your saved look never changes.")
    function nameOf(cls) { return AppCatalog.labelForEntry(AppCatalog.entryForClass(cls), cls) }
    // open windows that are not known as games, one per app
    readonly property var openApps: [...new Set(Hyprland.toplevels.values.map(t => String(t.lastIpcObject?.class || "").toLowerCase()))]
        .filter(c => c && !GameService.isGame(c)).sort()
    GridLayout {
        Layout.fillWidth: true
        columns: width < 280 ? 2 : 4
        columnSpacing: 4
        rowSpacing: 4
        Repeater {
            model: ContextProfile.choices
            delegate: CustomizerChoice {
                required property string modelData
                text: modelData.toUpperCase()
                active: ContextProfile.selection === modelData
                hint: ContextProfile.hints[modelData]
                onPicked: ShellState.set("layout", "contextProfile", modelData)
            }
        }
    }
    CustomizerLabel {
        Layout.fillWidth: true
        text: (ContextProfile.hints[ContextProfile.current] || ContextProfile.hints[ContextProfile.selection] || "") + (ContextProfile.pollScale > 1 ? "\n" + qsTr("Background checks run %1 times less often.").arg(ContextProfile.pollScale) : "")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeText
        wrapMode: Text.WordWrap
    }
    TacticalToggle {
        settingsRow: true
        settingFile: "layout"
        settingPath: "batterySaver"
        label: qsTr("Save power on battery")
        checked: (ShellState.layout || {}).batterySaver !== false
        onToggled: on => ShellState.set("layout", "batterySaver", on)
    }
    TacticalToggle {
        settingsRow: true
        settingFile: "layout"
        settingPath: "contextAutoPower"
        label: qsTr("Switch the power mode too")
        checked: (ShellState.layout || {}).contextAutoPower === true
        onToggled: on => ShellState.set("layout", "contextAutoPower", on)
    }
    TacticalToggle {
        settingsRow: true
        settingFile: "hud"
        settingPath: "codingWidgetsAuto"
        label: qsTr("Show coding widgets while coding")
        checked: ShellState.hud ? ShellState.hud.codingWidgetsAuto !== false : true
        onToggled: on => ShellState.set("hud", "codingWidgetsAuto", on)
    }
    TacticalToggle {
        settingsRow: true
        settingFile: "layout"
        settingPath: "games.pause"
        label: qsTr("Pause the wallpaper and effects during full screen games")
        checked: GameService.pauses
        onToggled: on => ShellState.set("layout", "games.pause", on)
    }
    CustomizerMore {
        text: qsTr("Your games")
        status: GameService.mine.length ? qsTr("%1 added").arg(GameService.mine.length) : ""
        CustomizerNote { text: qsTr("Steam games, Minecraft, installed games and full screen Windows games are recognised on their own. For any other, open the game, then add it here.") }
        Flow {
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: GameService.mine
                CustomizerChoice {
                    required property string modelData
                    text: root.nameOf(modelData) + "  ×"; hint: qsTr("Remove %1 from your games").arg(root.nameOf(modelData))
                    implicitWidth: Math.max(60, captionWidth + 14); implicitHeight: 24; Layout.fillWidth: false
                    onPicked: GameService.remove(modelData)
                }
            }
            Repeater {
                model: root.openApps
                CustomizerChoice {
                    required property string modelData
                    text: "+ " + root.nameOf(modelData); hint: qsTr("Treat %1 as a game").arg(root.nameOf(modelData))
                    implicitWidth: Math.max(60, captionWidth + 14); implicitHeight: 24; Layout.fillWidth: false
                    onPicked: GameService.add(modelData)
                }
            }
        }
    }
}
