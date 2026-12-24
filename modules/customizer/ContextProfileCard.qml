pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

CustomizerCard {
    id: root
    title: qsTr("Context profile")
    badge: ContextProfile.current.toUpperCase()
    searchWords: "gaming battery focus presentation music coding polling power profile"
    description: qsTr("The shell can work lighter or quieter depending on what you do. AUTO picks for you. Your saved look never changes.")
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
        font.pixelSize: Theme.sizeRead
        wrapMode: Text.WordWrap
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
}
