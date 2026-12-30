pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// ScreenFrameFinish — BAR › SCREEN FRAME: what the frame is filled with. Its border is in ScreenFrameBorder.
ColumnLayout {
    id: root
    readonly property var cfg: ShellState.bezelCfg
    readonly property var finish: ShellState.bezelFinish
    spacing: 4
    Layout.fillWidth: true

    CustomizerLabel { text: qsTr("Frame fill"); color: Theme.text; font.pixelSize: Theme.sizeText }
    // one picker for the one key: two half-pickers used to share geometry.bezel.fill, so the sibling row always
    // looked unset and the panel could never show which of the five modes was active
    CustomizerFlowPicker {
        showLabel: true
        label: qsTr("Fill style")
        options: [{ v: "", t: qsTr("Auto") }, { v: "solid", t: qsTr("Solid") }, { v: "glass", t: qsTr("Glass") },
                  { v: "tinted", t: qsTr("Tinted") }, { v: "gradient", t: qsTr("Gradient") }, { v: "none", t: qsTr("Clear") }]
        current: root.cfg.fill || ""
        onChose: v => root.setValue("fill", v || undefined)
    }
    CustomizerLabel {
        visible: !root.cfg.fill
        text: qsTr("Auto follows the top bar when a bar is attached. Otherwise it uses a solid fill.")
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Fill colour")
        options: [{ v: "", t: qsTr("Background") }, { v: "surface", t: qsTr("Panel") },
                  { v: "elevated", t: qsTr("Card") }]
        current: root.cfg.fillColor || ""
        onChose: v => root.setValue("fillColor", v)
    }
    CustomizerSlider {
        label: qsTr("Fill opacity")
        enabled: root.finish.fill !== "none"
        settingFile: "geometry"; settingPath: "bezel.opacity"
        from: 0; to: 1; step: 0.01; unit: "%"
        value: root.finish.opacity
        Layout.fillWidth: true
        onMoved: v => root.setValue("opacity", v)
    }

    function setValue(key, value) {
        ShellState.set("geometry", "bezel." + key, value)
    }
}
