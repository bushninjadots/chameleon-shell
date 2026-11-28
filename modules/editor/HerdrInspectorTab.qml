pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// Inspector tab for the Herdr module: how the drawer opens and which layout it starts in.
ColumnLayout {
    id: tab
    required property string mk
    required property var ov
    spacing: 6

    component ChoiceRow: RowLayout {
        id: choice
        required property string label
        required property string key
        required property string fallback
        required property var choices
        Layout.fillWidth: true
        spacing: 4
        EditorLabel { text: choice.label; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
        Repeater {
            model: choice.choices
            EditorChip {
                required property var modelData
                text: modelData.t
                active: (tab.ov[choice.key] || choice.fallback) === modelData.v
                onPicked: ShellState.setModule(tab.mk, choice.key, modelData.v)
            }
        }
    }

    ChoiceRow {
        label: "TRIGGER"; key: "herdrTrigger"; fallback: "hover-pin"
        choices: [{ v: "hover-pin", t: "HOV+PIN" }, { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }]
    }
    ChoiceRow {
        label: "DRAWER"; key: "herdrDrawerLayout"; fallback: "split"
        choices: [{ v: "split", t: "SPLIT" }, { v: "trace", t: "TRACE" }, { v: "compact", t: "COMPACT" }]
    }
    EditorLabel {
        Layout.fillWidth: true
        text: "Keyboard: qs ipc call herdr toggle"
        color: Theme.muted
        font.pixelSize: Theme.sizeXs
    }
}
