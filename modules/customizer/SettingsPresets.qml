import QtQuick
import QtQuick.Layouts
import qs.services

// SettingsPresets — the preset front door of SYS.CFG (five named looks + the long tail).
ColumnLayout {
    id: root
    signal preview(string name, string label)

    Layout.fillWidth: true
    spacing: 16

    CustomizerLabel { text: "PRESETS"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }

    GridLayout {
        Layout.fillWidth: true
        columns: 3
        rowSpacing: 4
        columnSpacing: 4
        Repeater {
            model: [ { v: "minimal-islands", t: "MINIMAL", h: "Islands, low density, no HUD" },
                     { v: "cyber-cockpit", t: "COCKPIT", h: "Notch chassis, chamfered islands" },
                     { v: "glass-pills", t: "GLASS PILLS", h: "Pill islands with glass fill" },
                     { v: "brutalist", t: "BRUTALIST", h: "24px bar, square edges, dense labels" },
                     { v: "hud-max", t: "HUD MAX", h: "Gradient fill, glow borders, dense" } ]
            CustomizerChoice {
                required property var modelData
                Layout.fillWidth: true
                text: modelData.t
                hint: modelData.h
                onPicked: root.preview(modelData.v, modelData.t)
            }
        }
    }

    CustomizerCard {
        title: "More presets"
        open: false
        GridLayout {
            Layout.fillWidth: true
            columns: 3
            rowSpacing: 4
            columnSpacing: 4
            Repeater {
                model: [ { v: "whisper-minimal", t: "WHISPER" }, { v: "rounded-islands", t: "ROUNDED" },
                         { v: "tactical-cockpit", t: "TACTICAL" }, { v: "monochrome-wireframe", t: "MONO" },
                         { v: "concept-clean", t: "CLOCK RAIL" }, { v: "concept-telemetry", t: "STATUS RAIL" } ]
                CustomizerChoice {
                    required property var modelData
                    text: modelData.t
                    onPicked: root.preview(modelData.v, modelData.t)
                }
            }
        }
    }
}
