pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// ThemeTab — THEME › COLOURS: palette, readability and colour fine-tuning. Motion lives in THEME › MOTION.
ColumnLayout {
    id: tab
    required property var ctx
    readonly property string settingsTab: "look"
    readonly property bool locked: ShellState.theme.lockPalette === true
    // Wallpaper colours on/off. A themed look (Neon Noir, Faultline) locks its own palette; choosing a source here is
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
        description: qsTr("Take colours from your wallpaper, or use a fixed set. The style below only applies while wallpaper colours are on.")
        badge: tab.locked ? qsTr("FROM LOOK") : tab.schemeLabel(WallpaperService.activeScheme)
        ColourSetPicker { onWallpaperChosen: tab.useSource("matugen") }
        CustomizerLabel { text: qsTr("LIGHT OR DARK"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            label: qsTr("Light or dark")
            options: [ { v: "dark", t: qsTr("DARK") }, { v: "light", t: qsTr("LIGHT") }, { v: "auto", t: qsTr("AUTO") } ]
            current: (ShellState.theme || {}).mode || "dark"
            onChose: v => ShellState.set("theme", "mode", v)
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            text: Theme.wantLight && !Theme.canLight
                ? (tab.locked ? qsTr("This look has no light version, so it stays dark.") : qsTr("Making the light palette…"))
                : qsTr("AUTO goes light on bright wallpapers. Apps themed by the wallpaper (terminal, GTK, browser) follow.")
        }
        CustomizerLabel {
            visible: tab.locked
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            text: qsTr("This look brings its own colours, so wallpaper changes won't recolour the shell.")
        }
        CustomizerChoice {
            visible: tab.locked
            text: qsTr("USE WALLPAPER COLOURS")
            onPicked: tab.useSource("matugen")
        }
        TacticalToggle { settingsRow: true;
            label: qsTr("Colours from wallpaper")
            checked: ShellState.theme.source === "matugen" && !tab.locked
            onToggled: on => tab.useSource(on ? "matugen" : "static")
            // source + the look's palette lock/restore tokens are one unit (useSource lifts the lock)
            resetOffered: ShellState.theme.source !== "matugen" || tab.locked
            resetAction: () => tab.useSource("matugen")
        }
        CustomizerLabel {
            visible: ShellState.theme.source === "matugen" && !Theme.matugenData
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            color: Theme.warning; font.pixelSize: Theme.sizeRead
            text: qsTr("[!] No wallpaper colours loaded — showing the fixed palette")
        }
        CustomizerLabel { visible: ShellState.theme.source === "matugen"; text: qsTr("Wallpaper extraction"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerFlowPicker {
            label: qsTr("Wallpaper extraction")
            visible: ShellState.theme.source === "matugen"
            options: [ { v: "auto", t: "AUTO" }, { v: "scheme-fidelity", t: "MATCH" }, { v: "scheme-tonal-spot", t: "SOFT" },
                       { v: "scheme-expressive", t: "BOLD" }, { v: "scheme-monochrome", t: "MONO" },
                       { v: "scheme-vibrant", t: "VIVID" }, { v: "scheme-content", t: "IMAGE" },
                       { v: "scheme-neutral", t: "NEUTRAL" }, { v: "scheme-rainbow", t: "RAINBOW" } ]
            current: ShellState.theme.matugenScheme || "auto"
            onChose: v => ShellState.set("theme", "matugenScheme", v)
        }
        CustomizerLabel {
            visible: ShellState.theme.source === "matugen"
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            text: qsTr("MATCH uses the image's own colours. SOFT calms them, BOLD and VIVID strengthen them, MONO is greyscale.")
        }
        // theme.palette: "oklch" builds the palette perceptually (services/theme/Oklch.js); off = the classic HSL pipeline
        TacticalToggle { settingsRow: true
            label: qsTr("Even shade steps")
            checked: (ShellState.theme || {}).palette !== "classic"
            onToggled: on => ShellState.set("theme", "palette", on ? "oklch" : "classic")
        }
        GridLayout {
            Layout.fillWidth: true; columns: 5; rowSpacing: 6; columnSpacing: 6; uniformCellWidths: true
            Repeater {
                model: [ { n: qsTr("BG"), c: Theme.base }, { n: qsTr("PANEL"), c: Theme.surface }, { n: qsTr("CARD"), c: Theme.elevated },
                         { n: qsTr("ACCENT"), c: Theme.signal }, { n: qsTr("OK"), c: Theme.nominal }, { n: qsTr("FAULT"), c: Theme.warning },
                         { n: qsTr("RIM 1"), c: Theme.prismPrimary }, { n: qsTr("RIM 2"), c: Theme.prismSecondary }, { n: qsTr("RIM 3"), c: Theme.prismTertiary } ]
                ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true; spacing: 3
                    Rectangle { Layout.fillWidth: true; implicitHeight: 14; color: parent.modelData.c; border.width: 1; border.color: Theme.hairline }
                    CustomizerLabel { text: parent.modelData.n; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                }
            }
        }
    }

    CustomizerCard {
        title: qsTr("Typography")
        description: qsTr("Choose the text size and the shell typeface. JetBrains Mono is clearest at compact shell sizes; DotMatrix is available for a retro look.")
        CustomizerPicker {
            label: qsTr("Text size")
            settingFile: "layout"
            settingPath: "textSize"
            options: [ { v: "normal", t: qsTr("NORMAL") }, { v: "large", t: qsTr("LARGE") }, { v: "larger", t: qsTr("LARGER") } ]
            current: ShellState.layout.textSize || "normal"
            onChose: v => ShellState.set("layout", "textSize", v)
        }
        CustomizerPicker {
            label: qsTr("Shell font")
            options: [
                { v: "DotMatrix Mono", t: qsTr("DOTMATRIX MONO") },
                { v: "DotMatrix Code", t: qsTr("DOTMATRIX CODE") },
                { v: "JetBrains Mono", t: qsTr("JETBRAINS MONO") }
            ]
            current: (ShellState.theme.fonts || {}).ui || "JetBrains Mono"
            onChose: v => {
                ShellState.set("theme", "fonts", { ui: v, display: v, mono: v })
            }
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            text: qsTr("DotMatrix Mono and Code share the same letter shapes. Code enables programming ligatures; the dotted strokes can be harder to read at small sizes.")
        }
        Text {
            Layout.fillWidth: true
            text: "a -> b   x => y   a != b   a === b   x <= y   ::   |>"
            color: Theme.text
            font.family: Theme.font
            font.features: Theme.fontFeatures
            font.pixelSize: Theme.sizeSm
            textFormat: Text.PlainText
            elide: Text.ElideRight
        }
    }

    ColorStyleCard { visible: Theme.fromMatugen && Theme.okPalette && !tab.locked }

    // every outline colour in one place: the shell's bars and panels, Hyprland's window borders, the focus frame overlay
    CustomizerCard {
        title: qsTr("Borders & outlines")
        description: qsTr("Use MATCH ALL to lock bars, focused window and overlay to one colour. Defaults differ: bars use a subtle rim line while focused windows use the full wallpaper accent.")
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("MATCH ALL (BARS + FOCUSED WINDOW + OVERLAY)"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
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
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.hairline; Accessible.ignored: true }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("BARS & PANELS (DEFAULT = SUBTLE RIM)"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            label: qsTr("Bar and panel border colour")
            options: [ { v: "", t: "RIM" }, { v: "hairline", t: "GREY" }, { v: "signal", t: "ACCENT" },
                       { v: "nominal", t: "OK" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "muted", t: "DIM" } ]
            current: (ShellState.geometry.global || {}).borderColor || ""
            onChose: v => ShellState.set("geometry", "global.borderColor", v)
        }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("FOCUSED WINDOW BORDER (DEFAULT = FULL ACCENT)"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            label: qsTr("Active border colour")
            options: [ { v: "auto", t: "AUTO" }, { v: "signal", t: "ACCENT" }, { v: "nominal", t: "OK" },
                       { v: "text", t: "TEXT" }, { v: "hairline", t: "GREY" }, { v: "none", t: "NONE" } ]
            current: tab.ctx.activeBorderRole
            onChose: v => tab.ctx.applyHyprBorder("active", v, tab.ctx.borderAngle)
        }
        CustomizerLabel { text: qsTr("OTHER WINDOW BORDERS"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            label: qsTr("Inactive border colour")
            options: [ { v: "auto", t: "AUTO" }, { v: "hairline", t: "GREY" }, { v: "muted", t: "DIM" }, { v: "base", t: "DARK" }, { v: "none", t: "NONE" } ]
            current: tab.ctx.inactiveBorderRole
            onChose: v => tab.ctx.applyHyprBorder("inactive", v, tab.ctx.borderAngle)
        }
        CustomizerLabel { text: qsTr("WINDOW FRAME OVERLAY"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            label: qsTr("Overlay colour")
            options: [ { v: "", t: "AUTO" }, { v: "signal", t: "ACCENT" }, { v: "nominal", t: "OK" }, { v: "text", t: "TEXT" }, { v: "hairline", t: "GREY" } ]
            current: (ShellState.geometry.windowFocus || {}).color || ""
            onChose: v => ShellState.set("geometry", "windowFocus.color", v)
        }
    }

    CustomizerCard {
        title: qsTr("Panel contrast")
        advanced: true
        description: qsTr("How panels stay readable over the wallpaper.")
        badge: qsTr("WALLPAPER %1% BRIGHT").arg(Math.round(WallpaperService.bgLuminance * 100))
        CustomizerPicker {
            label: qsTr("HUD contrast")
            options: [ { v: "auto", t: qsTr("AUTO") }, { v: "scrim", t: qsTr("DIM BACKDROP") },
                       { v: "dark", t: qsTr("DARK TEXT") }, { v: "light", t: qsTr("LIGHT TEXT") } ]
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
        CustomizerChoice { text: qsTr("↺ RESET TWEAKS"); onPicked: ShellState.set("theme", "hsl", { hue: 0, saturation: 0, contrast: 0 }) }
    }
}
