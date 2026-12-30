pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../bar/ModuleCatalog.js" as Catalog

// ModuleFind — what search (Ctrl+K) lists for the options of single modules. Those rows are only built while a module is
// open in Bar modules, so search could not see them. Picking one opens its module and lands on the row itself; a module
// that is on no bar says so. An entry steps aside once the real row is there (SettingsIndex.search).
Item {
    id: root
    required property var card           // ModuleListCard: where a module that is on no bar lands
    visible: false
    readonly property var options: [
        { key: "weather", label: "Weather units", words: "weather temperature celsius fahrenheit degrees units" },
        { key: "weather", label: "Weather place", words: "weather city location town" },
        { key: "clock", label: "Clock style", words: "clock glitch" },
        { key: "workspaces", label: "Workspace style", words: "workspaces squares pills chevrons sectors" },
        { key: "overview", label: "Overview layout", words: "overview module grid strip" },
        { key: "player", label: "Lyric line in pill", words: "media player lyrics words song" },
        { key: "pinned", label: "Pinned apps", words: "pinned apps favourites favorites" }
    ]
    Repeater {
        model: root.options
        Item {
            id: opt
            required property var modelData
            readonly property string landsOn: opt.modelData.label
            // opens the module that has this option; false when it is nowhere on screen
            function openModule() {
                const at = Catalog.locateAnywhere(ShellState.layout, opt.modelData.key)
                if (!at) { Ui.settingsSearchError = qsTr("%1 is not on a bar yet. Add it at the end of Bar modules, then its options show.").arg(Catalog.label(opt.modelData.key)); return false }
                const section = at.corner || at.section || "notch" + at.bay
                Ui.settingsFocusModule = ""
                Ui.settingsFocusModule = Catalog.keyOf(at.barId || "corner", section, opt.modelData.key)
                return true
            }
            Component.onCompleted: Ui.registerSettingsEntry({ tab: "bar", section: "modules", card: root.card.title, label: opt.modelData.label, kind: "module",
                                                              keywords: opt.modelData.words, item: opt, cardItem: root.card })
            Component.onDestruction: Ui.unregisterSettingsEntry(opt)
        }
    }
}
