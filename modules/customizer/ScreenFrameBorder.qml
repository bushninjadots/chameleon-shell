pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.island

// ScreenFrameBorder — BAR › SCREEN FRAME: the line along the inside of the screen frame. One switch, separate from the bar's
// own border (Shadows.lined.frame), then its style, colour and width.
ColumnLayout {
    id: root
    readonly property var cfg: ShellState.bezelCfg
    readonly property var finish: ShellState.bezelFinish
    readonly property bool on: finish.border !== "none"
    readonly property string colorMode: cfg.borderColorMode || (cfg.borderColor ? (String(cfg.borderColor).startsWith("#") ? "custom" : "theme") : "window")
    readonly property var themeColors: [
        { v: "hairline", t: qsTr("Grey") }, { v: "decor", t: qsTr("Accent") },
        { v: "text", t: qsTr("Text") }, { v: "muted", t: qsTr("Dim") }
    ]
    spacing: 8
    Layout.fillWidth: true

    function setValue(key, value) { ShellState.set("geometry", "bezel." + key, value) }
    function turn(on) {
        Shadows.setLines("frame", on)
        if (on && root.finish.border === "none") root.setValue("border", "hairline")      // the frame, or the bar it follows, said none
    }

    TacticalToggle {
        settingsRow: true
        label: qsTr("Screen frame border")
        checked: root.on
        onToggled: on => root.turn(on)
        resetOffered: root.on                 // Shadows.setLines writes the whole of layout.shadows: only this part goes back
        resetAction: () => root.turn(false)
    }
    CustomizerFlowPicker {
        visible: root.on
        showLabel: true
        label: qsTr("Screen frame border style")
        options: [{ v: "", t: qsTr("Auto") }, { v: "hairline", t: qsTr("Solid line") },
                  { v: "double-bevel", t: qsTr("Bevel") }, { v: "accent", t: qsTr("Accent") },
                  { v: "glow", t: qsTr("Glow") }]
        current: ["hairline", "double-bevel", "accent", "glow"].indexOf(root.cfg.border) >= 0 ? root.cfg.border : ""
        onChose: v => root.setValue("border", v || undefined)
    }
    CustomizerFlowPicker {
        visible: root.on
        showLabel: true
        label: qsTr("Screen frame border colour")
        options: [{ v: "window", t: qsTr("Match windows") }, { v: "shell", t: qsTr("Match shell") }, { v: "theme", t: qsTr("Theme colour") },
                  { v: "custom", t: qsTr("My own") }]
        current: root.colorMode
        onChose: v => root.setValue("borderColorMode", v)
    }
    RowLayout {
        visible: root.on
        Layout.fillWidth: true
        spacing: 8
        Rectangle {
            implicitWidth: 18
            implicitHeight: 12
            color: Theme.namedColor(root.finish.borderColor, Theme.rimLine)
            border.width: 1
            border.color: Theme.hairline
            Accessible.ignored: true
        }
        CustomizerNote {
            text: root.colorMode === "window" ? qsTr("The same colour and width as the border of the focused window. Pick another to set your own width.")
                  : root.colorMode === "shell" ? qsTr("The border colour of the bars and panels.")
                  : root.colorMode === "theme" ? qsTr("It changes with the wallpaper.")
                  : qsTr("Type a six-digit hex colour. It stays the same when the wallpaper changes.")
        }
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Which theme colour")
        visible: root.on && root.colorMode === "theme"
        options: root.themeColors
        current: root.finish.borderColor
        onChose: v => root.setValue("borderThemeColor", v)
    }
    RowLayout {
        visible: root.on && root.colorMode === "custom"
        IslandField {
            id: rgb
            text: root.cfg.borderCustomColor || (/^#[0-9a-f]{6}$/i.test(root.cfg.borderColor) ? root.cfg.borderColor : "")
            placeholder: qsTr("Hex colour, six digits")
            maximumLength: 7
            validator: RegularExpressionValidator { regularExpression: /^#[0-9a-fA-F]{6}$/ }
            Layout.fillWidth: true
            onAccepted: if (acceptable) root.setValue("borderCustomColor", text)
        }
        CustomizerChoice {
            text: qsTr("Apply colour")
            enabled: rgb.acceptable
            onPicked: root.setValue("borderCustomColor", rgb.text)
        }
    }
    CustomizerSlider {
        visible: root.on && root.colorMode !== "window"
        label: qsTr("Screen frame border width")
        settingFile: "geometry"; settingPath: "bezel.borderWidth"
        from: 1; to: 4; step: 1; unit: "px"; displayScale: 1
        value: root.finish.borderWidth
        Layout.fillWidth: true
        onMoved: v => root.setValue("borderWidth", v)
    }
}
