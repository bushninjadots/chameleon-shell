pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../../services/state/StateHelpers.js" as StateHelpers

// RadioCard — PANELS › RADIO: the switch for the whole station, and its button on the bar. Everything else about the station is in its own panel.
CustomizerCard {
    id: card
    readonly property bool on: RadioService.enabled
    badge: (RadioService.link === "ok" && !RadioService.on ? qsTr("Silent") : RadioService.status).toUpperCase()
    title: qsTr("Pirate radio")
    searchWords: "systemma fm station phone in hosts"
    description: qsTr("A radio station that broadcasts from inside this computer. Its button opens the panel; right-click turns the sound on or off.")
    TacticalToggle {
        settingsRow: true
        label: qsTr("Radio")
        checked: card.on
        onToggled: on => ShellState.editLayout(L => { (L.radio = L.radio || {}).enabled = on; return on ? StateHelpers.putOnBar(L, "radio") || true : StateHelpers.takeOffBar(L, "radio") || true })
    }
    CustomizerNote { text: card.on ? qsTr("When this is off, nothing of the radio runs and its button is gone. The voices stay on the disk, so it comes back quickly.") : qsTr("Nothing of the radio is running. Switch it on and its button comes back to the bar.") }
    TacticalToggle {
        visible: card.on
        settingsRow: true
        label: qsTr("Radio on the bar")
        checked: StateHelpers.onBar(ShellState.layout, "radio")
        onToggled: on => ShellState.editLayout(L => on ? StateHelpers.putOnBar(L, "radio") : StateHelpers.takeOffBar(L, "radio"))
    }
}
