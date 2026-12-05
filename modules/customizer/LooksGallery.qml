pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer.pen

// LooksGallery — HOME's one preset gallery: all 18 presets, grouped Everyday / Cockpit / Themed. It replaces the old
// Presets card (HOME) and the Looks card (STYLE). Picking one previews it through the 10 s auto-revert (ctx.previewPreset).
// Themed looks keep the rich row: their palette and display face, read from presets/<id>.json.
CustomizerCard {
    id: card
    required property var ctx
    property string picked: ""
    readonly property var everyday: [
        { v: "minimal-islands", t: "MINIMAL", h: "Floating islands, low density" },
        { v: "classic-island", t: "CLASSIC ISLAND", h: "One glass notch island, rounded" },
        { v: "rounded-islands", t: "ROUNDED", h: "Solid rounded islands" },
        { v: "glass-pills", t: "GLASS PILLS", h: "Pill islands with glass fill" },
        { v: "whisper-minimal", t: "WHISPER", h: "Frameless, centred, barely there" } ]
    readonly property var cockpit: [
        { v: "cyber-cockpit", t: "COCKPIT", h: "Notch chassis, chamfered islands" },
        { v: "tactical-cockpit", t: "TACTICAL", h: "Notch chassis, bevelled borders" },
        { v: "monochrome-wireframe", t: "MONO WIRE", h: "Chamfered notch, monochrome lines" },
        { v: "hud-max", t: "DENSE MAX", h: "Gradient fill, glow borders, dense" },
        { v: "brutalist", t: "BRUTALIST", h: "24 px bar, square edges, dense labels" } ]
    readonly property var themed: [
        { v: "faultline", t: "Faultline", d: "Split corner controls, full-height event rail, windows pressed into a dot-field fault line" },
        { v: "daybreak-desk", t: "Daybreak Desk", d: "Paper and cobalt: workspace stations, notification drawer, contour sun wallpaper" },
        { v: "shard", t: "Shard", d: "Asymmetric chamfers, notched bar, cool contours" },
        { v: "monolith", t: "Monolith", d: "Hard edges, monospace, opaque slabs, left rail" },
        { v: "soft-drift", t: "Soft Drift", d: "Circular arcs, translucent, slow springs, light" },
        { v: "signal-brutal", t: "Signal Brutal", d: "Thick borders, hard shadows, right bar, loud accent" },
        { v: "neon-noir", t: "Neon Noir", d: "Retro cyberpunk futurism: HUD rail, synth grid, CRT glow" },
        { v: "overcast-relay", t: "Overcast Relay", d: "Desolate sci-fi courier: hairline route bar, fog, rain, pale gold" } ]
    function preview(v, label) { card.picked = v; card.ctx.previewPreset(v, label) }
    function live(v) { return card.picked === v && card.ctx.countdown > 0 }

    title: "Looks"
    badge: card.picked.length > 0 && card.ctx.countdown > 0 ? "PREVIEW · " + card.picked.toUpperCase().replace(/-/g, " ") : "18 LOOKS"
    description: "A look replaces the bar, shape and colours together. Preview one: it reverts in 10 s unless you keep it."

    Repeater {
        model: [ { g: "EVERYDAY", list: card.everyday }, { g: "COCKPIT", list: card.cockpit } ]
        ColumnLayout {
            id: grp
            required property var modelData
            Layout.fillWidth: true
            spacing: 4
            CustomizerLabel { text: grp.modelData.g; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            GridLayout {
                Layout.fillWidth: true
                columns: 3; rowSpacing: 4; columnSpacing: 4
                Repeater {
                    model: grp.modelData.list
                    CustomizerChoice {
                        required property var modelData
                        Layout.fillWidth: true
                        text: modelData.t
                        hint: modelData.h
                        active: card.live(modelData.v)
                        onPicked: card.preview(modelData.v, modelData.t)
                    }
                }
            }
        }
    }
    CustomizerLabel { text: "THEMED"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    Repeater {
        model: card.themed
        PenLookRow {
            required property var modelData
            Layout.fillWidth: true
            presetId: modelData.v
            name: modelData.t
            desc: modelData.d
            active: card.live(modelData.v)
            onActivated: card.preview(modelData.v, modelData.t.toUpperCase())
        }
    }
}
