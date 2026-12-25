pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../../services/state/StateHelpers.js" as StateHelpers
import "../../services/radio/RadioLogic.js" as Logic

// RadioCard — PANELS › RADIO: the switch for the whole station, its button on the bar, the AI model for the phone, and a way to take its files off the disk. Everything else about the station is in its own panel.
CustomizerCard {
    id: card
    readonly property bool on: RadioService.enabled
    badge: (RadioService.link === "ok" && !RadioService.on ? qsTr("Silent") : RadioService.status).toUpperCase()
    title: qsTr("Pirate radio")
    searchWords: "systemma fm station phone in hosts remove delete files disk ai model download"
    description: qsTr("A radio station that broadcasts from inside this computer. Its button opens the panel; right-click turns the sound on or off.")
    property bool sure: false
    function turn(on) { ShellState.editLayout(L => { (L.radio = L.radio || {}).enabled = on; return on ? StateHelpers.putOnBar(L, "radio") || true : StateHelpers.takeOffBar(L, "radio") || true }) }
    function look() { if (visible) RadioService.measure() }   // only while someone sees it
    Component.onCompleted: look()
    onVisibleChanged: look()
    Connections { target: RadioService; function onLinkChanged() { card.look() } }   // it may just have fetched its voices
    TacticalToggle {
        settingsRow: true
        label: qsTr("Radio")
        checked: card.on
        enabled: !RadioService.removing
        onToggled: on => card.turn(on)
    }
    CustomizerNote { text: card.on ? qsTr("It runs while you listen and stops by itself a few minutes after you turn it off. Switch it off here and its button is gone too. The voices stay on the disk, so it comes back quickly.") : qsTr("Nothing of the radio is running. Switch it on and its button comes back to the bar.") }
    TacticalToggle {
        visible: card.on
        settingsRow: true
        label: qsTr("Radio on the bar")
        checked: StateHelpers.onBar(ShellState.layout, "radio")
        onToggled: on => ShellState.editLayout(L => on ? StateHelpers.putOnBar(L, "radio") : StateHelpers.takeOffBar(L, "radio"))
    }
    RadioPart {
        visible: card.on && RadioService.files.voices
        part: "ai"
        here: RadioService.files.ai
        title: qsTr("AI answers")
        size: qsTr("%1 GB").arg("2.5")
        words: qsTr("Phone the hosts about anything: they chat, joke and remember what you just said. Without it they only answer questions about this computer. It needs about 5 GB of memory during a call, can be slow, and runs only on this computer.")
    }
    RadioPart {
        visible: card.on && RadioService.files.voices
        part: "ears"
        here: RadioService.files.ears
        title: qsTr("Phoning in by voice")
        size: qsTr("%1 MB").arg(250)
        words: qsTr("Hold the button and talk: your question is recognised on this computer and not kept. Without it you type your question.")
    }
    CustomizerChoice {
        Layout.topMargin: 12
        readonly property string size: Logic.size(RadioService.files.bytes)
        visible: size !== "" || RadioService.removing
        enabled: !RadioService.removing && !RadioService.fetching
        text: RadioService.removing ? qsTr("REMOVING") : card.sure ? qsTr("CONFIRM: REMOVE ALL (%1)").arg(size) : qsTr("REMOVE ALL OF THE RADIO (%1)").arg(size)
        onPicked: {
            if (!card.sure) { card.sure = true; unsure.restart(); return }
            card.sure = false
            RadioService.removeFiles()
            card.turn(false)
        }
    }
    CustomizerNote { visible: card.sure; text: qsTr("This also switches the radio off. The voices, the AI model and the log go; to use the radio again, the voices must be downloaded again (600 MB).") }
    Timer { id: unsure; interval: 6000; onTriggered: card.sure = false }
    CustomizerNote { visible: !RadioService.removing && !RadioService.fetching && RadioService.why !== ""; text: RadioService.why }
}
