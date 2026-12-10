pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// Inspector tab for the Herdr module: how the drawer opens, how the bar reads, which drawer layout it starts in,
// and whether events drop an announcement out of the bar. Values persist as module overrides.
ColumnLayout {
    id: tab

    required property string mk
    required property var ov

    spacing: Theme.spaceSm

    component ChoiceRow: RowLayout {
        id: choice
        required property string label
        required property string key
        required property var fallback
        required property var choices
        Layout.fillWidth: true
        spacing: Theme.spaceXs
        EditorLabel { text: choice.label; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
        Repeater {
            model: choice.choices
            EditorChip {
                required property var modelData
                text: modelData.t
                // `??`, not `||`: a stored `false` (ANNOUNCE OFF) must not fall back to the default
                active: (tab.ov[choice.key] ?? choice.fallback) === modelData.v
                onPicked: ShellState.setModule(tab.mk, choice.key, modelData.v)
            }
        }
    }

    ChoiceRow {
        label: "TRIGGER"; key: "herdrTrigger"; fallback: "hover-pin"
        choices: [{ v: "hover-pin", t: "HOV+PIN" }, { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }]
    }
    ChoiceRow {
        label: "BAR STYLE"; key: "herdrBarStyle"; fallback: "quiet"
        choices: [{ v: "quiet", t: "QUIET" }, { v: "notch-ears", t: "EARS" }, { v: "telemetry", t: "TELEM" }]
    }
    ChoiceRow {
        label: "DRAWER"; key: "herdrDrawerLayout"; fallback: "flyout"
        choices: [{ v: "flyout", t: "FLYOUT" }, { v: "split", t: "SPLIT" }, { v: "compact", t: "COMPACT" }, { v: "trace", t: "TRACE" }]
    }
    ChoiceRow {
        label: "ANNOUNCE"; key: "herdrAnnounce"; fallback: true
        choices: [{ v: true, t: "ON" }, { v: false, t: "OFF" }]
    }
    EditorLabel {
        Layout.fillWidth: true
        text: "Shortcut: qs ipc call herdr toggle | openTab 0/1"
        color: Theme.muted
        font.pixelSize: Theme.sizeXs
        wrapMode: Text.Wrap
    }
}
