pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.island

ColumnLayout {
    id: root
    readonly property var cfg: ShellState.bezelCfg
    readonly property var finish: ShellState.bezelFinish
    readonly property bool borderOn: finish.border !== "none"
    readonly property string colorMode: cfg.borderColorMode || (cfg.borderColor ? (String(cfg.borderColor).startsWith("#") ? "custom" : "theme") : "window")
    readonly property var themeColors: [
        { v: "hairline", t: qsTr("Hairline") }, { v: "decor", t: qsTr("Accent") },
        { v: "text", t: qsTr("Text") }, { v: "muted", t: qsTr("Muted") }
    ]
    readonly property string borderStyle: ["hairline", "double-bevel", "accent", "glow", "none"].indexOf(cfg.border) >= 0 ? cfg.border : ""
    spacing: 4
    Layout.fillWidth: true

    CustomizerLabel { text: qsTr("Frame fill"); color: Theme.text; font.pixelSize: Theme.sizeMd }
    CustomizerLabel { text: qsTr("Fill style"); color: Theme.textSecondary }
    // one picker for the one key: two half-pickers used to share geometry.bezel.fill, so the sibling row always
    // looked unset and the panel could never show which of the five modes was active
    CustomizerFlowPicker {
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
    CustomizerLabel { text: qsTr("Fill color"); color: Theme.textSecondary }
    CustomizerPicker {
        label: qsTr("Fill colour")
        options: [{ v: "", t: qsTr("Theme base") }, { v: "surface", t: qsTr("Surface") },
                  { v: "elevated", t: qsTr("Elevated") }]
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

    CustomizerLabel { text: qsTr("Border"); color: Theme.text; font.pixelSize: Theme.sizeMd }
    CustomizerLabel { text: qsTr("Border style"); color: Theme.textSecondary }
    CustomizerPicker {
        label: qsTr("Border style")
        options: [{ v: "", t: qsTr("Auto") }, { v: "hairline", t: qsTr("Solid line") },
                  { v: "double-bevel", t: qsTr("Bevel") }, { v: "accent", t: qsTr("Accent") },
                  { v: "glow", t: qsTr("Glow") }, { v: "none", t: qsTr("Off") }]
        current: root.borderStyle
        onChose: v => root.setValue("border", v || undefined)
    }
    CustomizerSlider {
        label: qsTr("Border width")
        settingFile: "geometry"; settingPath: "bezel.borderWidth"
        enabled: root.borderOn && root.colorMode !== "window"
        from: 1; to: 4; step: 1; unit: "px"; displayScale: 1
        value: root.finish.borderWidth
        Layout.fillWidth: true
        onMoved: v => root.setValue("borderWidth", v)
    }
    RowLayout {
        CustomizerLabel { text: qsTr("Border color"); color: Theme.textSecondary }
        Rectangle {
            visible: root.borderOn
            implicitWidth: 18
            implicitHeight: 12
            color: Theme.namedColor(root.finish.borderColor, Theme.rimLine)
            border.width: 1
            border.color: Theme.hairline
        }
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Border colour source")
        enabled: root.borderOn
        options: [{ v: "window", t: qsTr("Match windows") }, { v: "shell", t: qsTr("Match shell") }, { v: "theme", t: qsTr("Theme color") },
                  { v: "custom", t: qsTr("Custom color") }]
        current: root.colorMode
        onChose: v => root.setValue("borderColorMode", v)
    }
    CustomizerLabel {
        text: root.colorMode === "window" ? qsTr("Uses the focused window's border: same colour and same width. Change it in THEME › COLOURS › Borders & outlines.")
              : root.colorMode === "shell" ? qsTr("Follows the shell-wide border color, including Matugen updates when the shell uses a palette color.")
              : root.colorMode === "theme" ? qsTr("Uses the selected color from the live Matugen palette.")
              : qsTr("Enter a six-digit RGB hex color. It stays fixed when the wallpaper changes.")
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    CustomizerPicker {
        label: qsTr("Border colour")
        visible: root.colorMode === "theme"
        enabled: root.borderOn
        options: root.themeColors
        current: root.finish.borderColor
        onChose: v => root.setValue("borderThemeColor", v)
    }
    RowLayout {
        visible: root.colorMode === "custom"
        enabled: root.borderOn
        IslandField {
            id: rgb
            text: root.cfg.borderCustomColor || (/^#[0-9a-f]{6}$/i.test(root.cfg.borderColor) ? root.cfg.borderColor : "")
            placeholder: qsTr("Border color hex")
            maximumLength: 7
            validator: RegularExpressionValidator { regularExpression: /^#[0-9a-fA-F]{6}$/ }
            Layout.fillWidth: true
            onAccepted: if (acceptable) root.setValue("borderCustomColor", text)
        }
        CustomizerChoice {
            text: qsTr("Apply color")
            enabled: rgb.acceptable
            onPicked: root.setValue("borderCustomColor", rgb.text)
        }
    }

    function setValue(key, value) {
        ShellState.set("geometry", "bezel." + key, value)
    }
}
