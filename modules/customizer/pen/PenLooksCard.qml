pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer

// PenLooksCard — the sandbox's "Direction" tab: eight looks, each a patch over the same tokens. Picking one previews it
// through the 10 s auto-revert (ctx.previewPreset), like SettingsPresets.
CustomizerCard {
    id: card
    required property var ctx
    property string picked: ""

    title: "Looks"
    badge: card.picked.length > 0 ? card.picked.toUpperCase().replace(/-/g, " ") : "8 DIRECTIONS"
    description: "Directions are patches over the same token set: structure stays, identity changes. Preview one, then keep or revert."

    Repeater {
        model: [ { v: "faultline", t: "Faultline", d: "Split corner controls, full-height event rail, windows pressed into a dot-field fault line" },
                 { v: "daybreak-desk", t: "Daybreak Desk", d: "Paper and cobalt: workspace stations, notification drawer, contour sun wallpaper" },
                 { v: "shard", t: "Shard", d: "Asymmetric chamfers, notched bar, cool contours" },
                 { v: "monolith", t: "Monolith", d: "Hard edges, monospace, opaque slabs, left rail" },
                 { v: "soft-drift", t: "Soft Drift", d: "Circular arcs, translucent, slow springs, light" },
                 { v: "signal-brutal", t: "Signal Brutal", d: "Thick borders, hard shadows, right bar, loud accent" },
                 { v: "neon-noir", t: "Neon Noir", d: "Retro cyberpunk futurism: HUD rail, synth grid, CRT glow" },
                 { v: "overcast-relay", t: "Overcast Relay", d: "Desolate sci-fi courier: hairline route bar, fog, rain, pale gold" } ]
        PenLookRow {
            required property var modelData
            Layout.fillWidth: true
            presetId: modelData.v
            name: modelData.t
            desc: modelData.d
            active: card.picked === modelData.v && card.ctx.countdown > 0
            onActivated: { card.picked = modelData.v; card.ctx.previewPreset(modelData.v, modelData.t.toUpperCase()) }
        }
    }
}
