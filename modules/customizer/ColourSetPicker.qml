pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services

// ColourSetPicker — STYLE › COLOUR: the colour set. WALLPAPER turns wallpaper colours (Matugen) on;
// NEON and RELAY are the fixed palettes kept from the Neon Noir and Overcast Relay looks (presets/colours/*.json, the
// only place their hex values live). A set locks the palette the same way a themed preset does
// (StateHelpers.mergePresetTheme): WALLPAPER (or applying a preset without a palette) restores what was there before.
// Everything else in the theme (fonts, motion, fine-tuning) is carried over untouched.
ColumnLayout {
    id: picker
    Layout.fillWidth: true
    spacing: Theme.spaceSm

    readonly property var setIds: ["neon", "relay"]
    property var sets: ({})                    // id → { name, description, tokens }
    readonly property var theme: ShellState.theme || ({})
    // the active set: a locked palette whose accents match one of the files
    readonly property string current: {
        if (!picker.theme.lockPalette) return "wallpaper"
        const t = picker.theme.tokens || {}
        for (const id of picker.setIds) {
            const s = picker.sets[id]
            if (s && s.tokens && s.tokens.accentSignal === t.accentSignal && s.tokens.chassisBase === t.chassisBase) return id
        }
        return "look"                           // a themed preset's own palette (Neon Noir, Faultline)
    }

    function keepTheme() {
        const t = ShellState.clone(ShellState.theme || {})
        for (const k of ["source", "tokens", "lockPalette", "restore"]) delete t[k]
        return t
    }
    // WALLPAPER means wallpaper colours: the host turns Matugen on after the lock is lifted (ThemeTab.useSource)
    signal wallpaperChosen()
    function choose(v) {
        if (v === "wallpaper") {
            if (picker.current !== "wallpaper") ShellState.applyPresetData({ theme: picker.keepTheme() })
            picker.wallpaperChosen()
            return
        }
        if (v === picker.current) return
        const s = picker.sets[v]
        if (!s || !s.tokens) return
        const t = picker.keepTheme()
        t.lockPalette = true
        t.tokens = ShellState.clone(s.tokens)
        ShellState.applyPresetData({ theme: t })
    }

    Repeater {
        model: picker.setIds
        delegate: Item {
            id: loader
            required property string modelData
            FileView {
                path: Quickshell.shellDir + "/presets/colours/" + loader.modelData + ".json"
                printErrors: false
                onLoaded: {
                    try {
                        const m = Object.assign({}, picker.sets)
                        m[loader.modelData] = JSON.parse(text())
                        picker.sets = m
                    } catch (e) {}
                }
            }
        }
    }

    CustomizerLabel { text: "Colour set"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        options: [ { v: "wallpaper", t: "WALLPAPER" }, { v: "neon", t: "NEON" }, { v: "relay", t: "RELAY" } ]
        current: picker.current
        onChose: v => picker.choose(v)
    }
    CustomizerLabel {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        text: picker.current === "wallpaper" ? (ShellState.theme.source === "matugen" ? "Colours come from the wallpaper and change with it."
                                                                                       : "Autogen is off: your own fixed colours, the wallpaper does not change them.")
            : picker.current === "look" ? "The current look brings its own colours. Pick a set to replace them."
            : (picker.sets[picker.current] || {}).description || ""
    }
}
