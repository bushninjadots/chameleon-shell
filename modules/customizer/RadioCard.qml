import QtQuick
import qs.services
import qs.components
import "../../services/state/StateHelpers.js" as StateHelpers

// RadioCard — PANELS › MUSIC: the radio button on the bar. Everything else about the station is in its own panel.
CustomizerCard {
    title: qsTr("Pirate radio")
    searchWords: "systemma fm station phone in hosts"
    description: qsTr("A radio station that broadcasts from inside this computer. Its button opens the panel; right-click turns the sound on or off.")
    TacticalToggle {
        settingsRow: true
        label: qsTr("Radio on the bar")
        checked: StateHelpers.onBar(ShellState.layout, "radio")
        onToggled: on => ShellState.editLayout(L => on ? StateHelpers.putOnBar(L, "radio") : StateHelpers.takeOffBar(L, "radio"))
    }
}
