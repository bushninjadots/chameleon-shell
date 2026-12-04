pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

ColumnLayout {
    id: tab
    required property var ctx
    readonly property string settingsTab: "theme"
    Layout.fillWidth: true
    spacing: 16

    CustomizerCard {
        title: "Colours"
        description: "Generate colours from the current wallpaper. Scheme changes apply while Autogen Palette is on."
        badge: WallpaperService.activeScheme.replace("scheme-", "").toUpperCase()
        TacticalToggle { settingsRow: true;
            label: "Autogen palette"
            checked: ShellState.theme.source === "matugen"
            onToggled: on => ShellState.set("theme", "source", on ? "matugen" : "static")
        }
        CustomizerLabel {
            visible: ShellState.theme.source === "matugen" && !Theme.matugenData
            color: Theme.warning; font.pixelSize: Theme.sizeRead
            text: "[!] no Matugen output at " + ShellState.theme.matugenPath + " — using static tokens"
        }
        CustomizerLabel { visible: ShellState.theme.source === "matugen"; text: "Wallpaper scheme"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            visible: ShellState.theme.source === "matugen"
            options: [ { v: "auto", t: "AUTO" }, { v: "scheme-fidelity", t: "FIDELITY" }, { v: "scheme-tonal-spot", t: "TONAL" },
                       { v: "scheme-expressive", t: "EXPR" }, { v: "scheme-monochrome", t: "MONO" },
                       { v: "scheme-vibrant", t: "VIBRANT" }, { v: "scheme-content", t: "CONTENT" },
                       { v: "scheme-neutral", t: "NEUTRAL" }, { v: "scheme-rainbow", t: "RAINBOW" } ]
            current: ShellState.theme.matugenScheme || "auto"
            onChose: v => ShellState.set("theme", "matugenScheme", v)
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            Repeater {
                model: [ { n: "BASE", c: Theme.base }, { n: "SURF", c: Theme.surface }, { n: "ELEV", c: Theme.elevated },
                         { n: "SIG", c: Theme.signal }, { n: "NOM", c: Theme.nominal }, { n: "WARN", c: Theme.warning } ]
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
        title: "Panel readability"
        advanced: true
        description: "Auto adapts the HUD scrim to the wallpaper. Scrim always backs transparent HUD; Dark/Light force the muted HUD ink tone."
        badge: "BG LUMA " + Math.round(WallpaperService.bgLuminance * 100) + "%"
        CustomizerPicker {
            options: [ { v: "auto", t: "AUTO" }, { v: "scrim", t: "SCRIM" }, { v: "dark", t: "DARK MUTED" }, { v: "light", t: "LIGHT MUTED" } ]
            current: ShellState.theme.hudContrast || "auto"
            onChose: v => ShellState.set("theme", "hudContrast", v)
        }
    }

    CustomizerCard {
        title: "Colour fine-tuning"
        advanced: true
        description: "Shift the accent palette without changing the wallpaper or the selected scheme."
        open: false
        CustomizerSlider { Layout.fillWidth: true; label: "Accent saturation"; from: -1; to: 1; value: (ShellState.theme.hsl || {}).saturation || 0
                           onMoved: v => ShellState.set("theme", "hsl.saturation", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Contrast"; from: -1; to: 1; value: (ShellState.theme.hsl || {}).contrast || 0
                           onMoved: v => ShellState.set("theme", "hsl.contrast", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Accent hue shift"; from: 0; to: 360; step: 1; unit: "°"; displayScale: 1; rainbow: true
                           value: (ShellState.theme.hsl || {}).hue || 0; onMoved: v => ShellState.set("theme", "hsl.hue", v) }
        CustomizerChoice { text: "↺ RESET COLOR SHIFTS"; onPicked: ShellState.set("theme", "hsl", { hue: 0, saturation: 0, contrast: 0 }) }
    }

    CustomizerCard {
        title: "Motion"
        description: "Reduced motion shortens Chameleon transitions. Hyprland window animations are controlled in Hypr."
        badge: Theme.reducedMotion ? "REDUCED" : Theme.motionName.toUpperCase()
        CustomizerLabel { text: "MOTION PRESET"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            options: [ { v: "m3", t: "M3" }, { v: "snappy", t: "SNAPPY" }, { v: "fluid", t: "FLUID" },
                       { v: "bouncy", t: "BOUNCY" }, { v: "smooth", t: "SMOOTH" }, { v: "fade", t: "FADE" },
                       { v: "pop", t: "POP" }, { v: "zoom", t: "ZOOM" } ]
            current: Theme.motionName
            onChose: v => ShellState.set("theme", "motion", v)
        }
        TacticalToggle { settingsRow: true;
            label: "Reduced motion"
            checked: Theme.reducedMotion
            onToggled: on => ShellState.set("theme", "reducedMotion", on)
        }
    }
}
