pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

ColumnLayout {
    id: root
    required property string barId
    required property bool frameless
    property bool single: false
    readonly property bool joined: ShellState.barInFrame(barId)
    Layout.fillWidth: true
    spacing: 4

    CustomizerLabel {
        visible: root.frameless || root.joined
        text: root.frameless ? qsTr("Frameless supplies no background or outline. Module backgrounds and outlines are hidden in this mode.")
              : qsTr("The screen frame supplies the surface for attached bar sections.")
        color: Theme.textSecondary
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    CustomizerChoice {
        visible: root.joined && !root.frameless
        text: qsTr("Open screen frame settings")
        onPicked: Ui.settingsTab = "windows/frames"
    }
    CustomizerLabel {
        visible: !root.frameless && !root.joined
        text: qsTr("Bar background · %1").arg(root.sourceLabel("fill", "solid"))
    }
    CustomizerPicker {
        label: qsTr("Fill")
        visible: !root.frameless && !root.joined
        options: [{ v: "", t: qsTr("Inherit") }, { v: "none", t: qsTr("None") }, { v: "solid", t: qsTr("Solid") },
                  { v: "glass", t: qsTr("Glass") }, { v: "tinted", t: qsTr("Tinted") }, { v: "gradient", t: qsTr("Gradient") }]
        current: root.overrideValue("fill")
        onChose: v => root.setOverride("fill", v)
    }
    CustomizerLabel {
        visible: !root.frameless && !root.joined
        text: qsTr("Bar outline · %1").arg(root.sourceLabel("border", "hairline"))
    }
    CustomizerFlowPicker {
        label: qsTr("Outline")
        visible: !root.frameless && !root.joined
        options: [{ v: "", t: qsTr("Inherit") }, { v: "none", t: qsTr("None") }, { v: "hairline", t: qsTr("Thin line") },
                  { v: "double-bevel", t: qsTr("Bevel") },
                  { v: "stepped", t: qsTr("Stepped") }, { v: "accent", t: qsTr("Accent") },
                  { v: "glow", t: qsTr("Glow") }, { v: "dashed", t: qsTr("Dashed") }]
        current: root.overrideValue("border")
        onChose: v => root.setOverride("border", v)
    }

    IslandBackgrounds { barId: root.barId; frameless: root.frameless; single: root.single }

    function sourceLabel(key, fallback) {
        const value = ShellState.barValue(barId, key) || fallback
        return overrideValue(key) ? qsTr("%1 (this bar)").arg(value) : qsTr("%1 (shell default)").arg(value)
    }

    function overrideValue(key) { return ShellState.get("geometry", "bars." + barId + "." + key) || "" }
    function setOverride(key, value) { ShellState.set("geometry", "bars." + barId + "." + key, value || undefined) }
}
