pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// ThemeTab — THEME › COLOURS & TEXT: palette, readability and colour fine-tuning. Motion lives in THEME › MOTION.
ColumnLayout {
    id: tab
    required property var ctx
    readonly property string settingsTab: "look"
    readonly property bool locked: ShellState.theme.lockPalette === true
    // Wallpaper colours on/off. A themed look (Neon Noir) locks its own palette; choosing a source here is
    // an explicit choice, so it also lifts that lock (your own colours come back as the static fallback), otherwise
    // the next preset would restore the look's saved source and flip the switch back.
    function useSource(src) {
        const th = ShellState.theme
        if (th.lockPalette === true) {
            if (th.restore && th.restore.tokens) ShellState.set("theme", "tokens", ShellState.clone(th.restore.tokens))
            ShellState.set("theme", "lockPalette", undefined)
            ShellState.set("theme", "restore", undefined)
        }
        ShellState.set("theme", "source", src)
    }
    Layout.fillWidth: true
    spacing: 16

    // the Matugen scheme ids in words people can read: what the style does to the wallpaper's colours
    readonly property var schemeNames: ({
        "auto": "AUTO", "scheme-fidelity": "MATCH", "scheme-tonal-spot": "SOFT", "scheme-expressive": "BOLD",
        "scheme-monochrome": "MONO", "scheme-vibrant": "VIVID", "scheme-content": "IMAGE",
        "scheme-neutral": "NEUTRAL", "scheme-rainbow": "RAINBOW" })
    function schemeLabel(id) { return tab.schemeNames[id] || "AUTO" }

    CustomizerCard {
        title: "Colours"
        searchWords: "matugen palette extraction scheme"
        description: qsTr("Take colours from your wallpaper, or use a fixed set.")
        badge: tab.locked ? qsTr("From look") : tab.schemeLabel(WallpaperService.activeScheme)
        ColourSetPicker { onSourceChosen: src => tab.useSource(src) }
        CustomizerPicker {
            showLabel: true
            label: qsTr("Light or dark")
            options: [ { v: "dark", t: qsTr("Dark") }, { v: "light", t: qsTr("Light") }, { v: "auto", t: qsTr("Auto") } ]
            current: (ShellState.theme || {}).mode || "dark"
            onChose: v => ShellState.set("theme", "mode", v)
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            color: Theme.textSecondary; font.pixelSize: Theme.sizeText
            text: Theme.wantLight && !Theme.canLight
                ? (tab.locked ? qsTr("This look has no light version, so it stays dark.") : qsTr("Making the light palette…"))
                : qsTr("Auto goes light on bright wallpapers. Apps themed by the wallpaper (terminal, GTK, browser) follow.")
        }
        CustomizerLabel {
            visible: ShellState.theme.source === "matugen" && !tab.locked && !Theme.matugenData
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            color: Theme.warning; font.pixelSize: Theme.sizeText
            text: qsTr("[!] No wallpaper colours loaded — showing the fixed palette")
        }
        CustomizerFlowPicker {
            showLabel: true
            label: qsTr("Wallpaper colour style")
            visible: ShellState.theme.source === "matugen" && !tab.locked
            options: [ { v: "auto", t: "AUTO" }, { v: "scheme-fidelity", t: "MATCH" }, { v: "scheme-tonal-spot", t: "SOFT" },
                       { v: "scheme-expressive", t: "BOLD" }, { v: "scheme-monochrome", t: "MONO" },
                       { v: "scheme-vibrant", t: "VIVID" }, { v: "scheme-content", t: "IMAGE" },
                       { v: "scheme-neutral", t: "NEUTRAL" }, { v: "scheme-rainbow", t: "RAINBOW" } ]
            current: ShellState.theme.matugenScheme || "auto"
            onChose: v => ShellState.set("theme", "matugenScheme", v)
        }
        CustomizerLabel {
            visible: ShellState.theme.source === "matugen" && !tab.locked
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            color: Theme.textSecondary; font.pixelSize: Theme.sizeText
            text: qsTr("Match uses the image's own colours. Soft calms them, Bold and Vivid strengthen them, Mono is greyscale.")
        }
        // theme.palette: "oklch" builds the palette perceptually (services/theme/Oklch.js); off = the classic HSL pipeline
        TacticalToggle { settingsRow: true
            label: qsTr("Smoother steps between shades")
            checked: (ShellState.theme || {}).palette !== "classic"
            onToggled: on => ShellState.set("theme", "palette", on ? "oklch" : "classic")
        }
        GridLayout {
            Layout.fillWidth: true; columns: 5; rowSpacing: 6; columnSpacing: 6; uniformCellWidths: true
            Repeater {
                model: [ { n: qsTr("Background"), c: Theme.base }, { n: qsTr("Panel"), c: Theme.surface }, { n: qsTr("Card"), c: Theme.elevated },
                         { n: qsTr("Accent"), c: Theme.signal }, { n: qsTr("OK"), c: Theme.nominal }, { n: qsTr("Fault"), c: Theme.warning },
                         { n: qsTr("Rim 1"), c: Theme.prismPrimary }, { n: qsTr("Rim 2"), c: Theme.prismSecondary }, { n: qsTr("Rim 3"), c: Theme.prismTertiary } ]
                ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true; spacing: 3
                    Rectangle { Layout.fillWidth: true; implicitHeight: 14; color: parent.modelData.c; border.width: 1; border.color: Theme.hairline }
                    CustomizerLabel { text: parent.modelData.n; color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
                }
            }
        }
    }

    CustomizerCard {
        title: qsTr("Text size and font")
        searchWords: "typography typeface"
        description: qsTr("Choose the text size and the shell typeface. JetBrains Mono is clearest at compact shell sizes; DotMatrix is available for a retro look.")
        CustomizerPicker {
            showLabel: true
            label: qsTr("Text size")
            settingFile: "layout"
            settingPath: "textSize"
            options: [ { v: "normal", t: qsTr("Normal") }, { v: "large", t: qsTr("Large") }, { v: "larger", t: qsTr("Larger") } ]
            current: ShellState.layout.textSize || "normal"
            onChose: v => ShellState.set("layout", "textSize", v)
        }
        CustomizerPicker {
            showLabel: true
            label: qsTr("Shell font")
            options: [
                { v: "DotMatrix Mono", t: qsTr("DotMatrix Mono") },
                { v: "DotMatrix Code", t: qsTr("DotMatrix Code") },
                { v: "JetBrains Mono", t: qsTr("JetBrains Mono") }
            ]
            current: (ShellState.theme.fonts || {}).ui || "JetBrains Mono"
            onChose: v => {
                ShellState.set("theme", "fonts", { ui: v, display: v, mono: v })
            }
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            color: Theme.textSecondary; font.pixelSize: Theme.sizeText
            text: qsTr("DotMatrix Mono and Code share the same letter shapes. Code enables programming ligatures; the dotted strokes can be harder to read at small sizes.")
        }
        Text {
            Layout.fillWidth: true
            text: "a -> b   x => y   a != b   a === b   x <= y   ::   |>"
            color: Theme.text
            font.family: Theme.font
            font.features: Theme.fontFeatures
            font.pixelSize: Theme.sizeRead
            textFormat: Text.PlainText
            elide: Text.ElideRight
        }
    }

    NightLightCard {}

    ColorStyleCard { visible: Theme.fromMatugen && Theme.okPalette && !tab.locked }

    // every outline colour in one place: the shell's bars and panels, Hyprland's window borders, the focus frame overlay
    CustomizerCard {
        title: qsTr("Borders & outlines")
        description: qsTr("The first row gives bars, the focused window and its frame one colour. Or open the line below and give each its own.")
        TacticalToggle {
            settingsRow: true
            label: qsTr("Borders around windows, widgets, bars and panels")
            settingFile: "layout"; settingPath: "shadows.lines"
            checked: Object.values(Shadows.lined).some(on => on)
            onToggled: on => Shadows.setLines("", on)
        }
        CustomizerNote { visible: Shadows.style === "mix"; text: qsTr("Some parts have borders and some have none. Choose them one by one in Desktop style, on Home.") }
        CustomizerNote { visible: !Object.values(Shadows.lined).some(on => on); text: qsTr("No lines: shadows hold your windows and widgets. The colours below are kept for when the lines are back. What is focused or picked still gets one.") }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("All of them"); color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: [ { b: "signal", h: "signal", t: "ACCENT" }, { b: "nominal", h: "nominal", t: "OK" },
                         { b: "text", h: "text", t: "TEXT" }, { b: "hairline", h: "hairline", t: "GREY" },
                         { b: "", h: "auto", t: "RESET" } ]
                CustomizerChoice {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData.t
                    active: ((ShellState.geometry.global || {}).borderColor || "") === modelData.b
                         && tab.ctx.activeBorderRole === modelData.h
                         && ((ShellState.geometry.windowFocus || {}).color || "") === modelData.b
                    onPicked: {
                        ShellState.set("geometry", "global.borderColor", modelData.b)
                        ShellState.set("geometry", "windowFocus.color", modelData.b)
                        tab.ctx.applyHyprBorder("active", modelData.h, tab.ctx.borderAngle)
                    }
                }
            }
        }
        CustomizerMore {
            text: qsTr("Set each colour on its own")
            CustomizerPicker {
                showLabel: true
                label: qsTr("Bar and panel border colour")
                options: [ { v: "", t: "RIM" }, { v: "hairline", t: "GREY" }, { v: "signal", t: "ACCENT" },
                           { v: "nominal", t: "OK" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "muted", t: "DIM" } ]
                current: (ShellState.geometry.global || {}).borderColor || ""
                onChose: v => ShellState.set("geometry", "global.borderColor", v)
            }
            CustomizerPicker {
                showLabel: true
                label: qsTr("Focused window border colour")
                options: [ { v: "auto", t: "AUTO" }, { v: "signal", t: "ACCENT" }, { v: "nominal", t: "OK" },
                           { v: "text", t: "TEXT" }, { v: "hairline", t: "GREY" }, { v: "none", t: "NONE" } ]
                current: tab.ctx.activeBorderRole
                onChose: v => tab.ctx.applyHyprBorder("active", v, tab.ctx.borderAngle)
            }
            CustomizerPicker {
                showLabel: true
                label: qsTr("Other window borders")
                options: [ { v: "auto", t: "AUTO" }, { v: "hairline", t: "GREY" }, { v: "muted", t: "DIM" }, { v: "base", t: "DARK" }, { v: "none", t: "NONE" } ]
                current: tab.ctx.inactiveBorderRole
                onChose: v => tab.ctx.applyHyprBorder("inactive", v, tab.ctx.borderAngle)
            }
            CustomizerPicker {
                showLabel: true
                label: qsTr("Window frame colour")
                options: [ { v: "", t: "AUTO" }, { v: "signal", t: "ACCENT" }, { v: "nominal", t: "OK" }, { v: "text", t: "TEXT" }, { v: "hairline", t: "GREY" } ]
                current: (ShellState.geometry.windowFocus || {}).color || ""
                onChose: v => ShellState.set("geometry", "windowFocus.color", v)
            }
        }
    }

    CustomizerCard {
        title: qsTr("Panel contrast")
        advanced: true
        open: false
        searchWords: "hud contrast"
        description: qsTr("How panels stay readable over the wallpaper. Auto picks by its brightness.")
        badge: qsTr("Wallpaper %1% bright").arg(Math.round(WallpaperService.bgLuminance * 100))
        CustomizerPicker {
            showLabel: true
            label: qsTr("Text on glass panels")
            options: [ { v: "auto", t: qsTr("Auto") }, { v: "scrim", t: qsTr("Dim backdrop") },
                       { v: "dark", t: qsTr("Dark text") }, { v: "light", t: qsTr("Light text") } ]
            current: ShellState.theme.hudContrast || "auto"
            onChose: v => ShellState.set("theme", "hudContrast", v)
        }
    }

    CustomizerCard {
        title: qsTr("Colour tweaks")
        advanced: true
        description: qsTr("Adjust the highlight colours. The wallpaper and style stay the same.")
        open: false
        CustomizerSlider { Layout.fillWidth: true; label: qsTr("Accent strength"); from: -1; to: 1; value: (ShellState.theme.hsl || {}).saturation || 0
                           onMoved: v => ShellState.set("theme", "hsl.saturation", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Contrast"; from: -1; to: 1; value: (ShellState.theme.hsl || {}).contrast || 0
                           onMoved: v => ShellState.set("theme", "hsl.contrast", v) }
        CustomizerSlider { Layout.fillWidth: true; label: qsTr("Hue turn"); from: 0; to: 360; step: 1; unit: "°"; displayScale: 1; rainbow: true
                           value: (ShellState.theme.hsl || {}).hue || 0; onMoved: v => ShellState.set("theme", "hsl.hue", v) }
        CustomizerChoice { text: qsTr("↺ Reset tweaks"); onPicked: ShellState.set("theme", "hsl", { hue: 0, saturation: 0, contrast: 0 }) }
    }
}
