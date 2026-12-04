pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer

// PenWallCard — the sandbox's procedural wallpaper (Material > Wallpaper): style plus seed, hue, spread, saturation,
// bands and scale, stored as layout.wallProcedural and layout.wallProceduralParams. "IMAGE" keeps the picked file.
CustomizerCard {
    id: card
    required property var ctx
    readonly property string style: (ShellState.layout || {}).wallProcedural || ""
    readonly property var params: (ShellState.layout || {}).wallProceduralParams || ({})
    // the sandbox defaults; a preset only lists what it changes
    readonly property var fallback: ({ seed: 7, hue: 205, hueSpread: 60, saturation: 0.55, bands: 9, scale: 1 })
    function param(k) { const v = Number(card.params[k]); return Number.isFinite(v) ? v : card.fallback[k] }
    function put(label, path, v) { card.ctx.risky(label, () => ShellState.set("layout", path, v)) }

    title: "Procedural wallpaper"
    open: false
    badge: card.style ? card.style.toUpperCase() + " · SEED " + card.param("seed") : "IMAGE"
    description: "Drawn by the shell from a seed instead of an image file. Every value redraws live."

    CustomizerPicker {
        options: [ { v: "", t: "IMAGE" }, { v: "contours", t: "CONTOURS" }, { v: "planes", t: "PLANES" },
                   { v: "field", t: "FIELD" }, { v: "grid", t: "GRID" }, { v: "terrain", t: "TERRAIN" },
                   { v: "faultline", t: "FAULTLINE" }, { v: "daybreak", t: "DAYBREAK" } ]
        current: card.style
        onChose: v => card.put(v ? "Wallpaper " + String(v).toUpperCase() : "Image wallpaper", "wallProcedural", v)
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        enabled: card.style !== ""
        opacity: enabled ? 1 : 0.5
        CustomizerSlider { Layout.fillWidth: true; label: "Seed"; from: 1; to: 99; step: 1; unit: ""; displayScale: 1
                           value: card.param("seed"); onMoved: v => card.put("Wallpaper seed", "wallProceduralParams.seed", Math.round(v)) }
        CustomizerSlider { Layout.fillWidth: true; label: "Hue"; from: 0; to: 360; step: 1; unit: "°"; displayScale: 1; rainbow: true
                           value: card.param("hue"); onMoved: v => card.put("Wallpaper hue", "wallProceduralParams.hue", Math.round(v)) }
        CustomizerSlider { Layout.fillWidth: true; label: "Hue spread"; from: 0; to: 220; step: 1; unit: "°"; displayScale: 1
                           value: card.param("hueSpread"); onMoved: v => card.put("Wallpaper hue spread", "wallProceduralParams.hueSpread", Math.round(v)) }
        CustomizerSlider { Layout.fillWidth: true; label: "Saturation"; from: 0; to: 1; step: 0.01
                           value: card.param("saturation"); onMoved: v => card.put("Wallpaper saturation", "wallProceduralParams.saturation", Math.round(v * 100) / 100) }
        CustomizerSlider { Layout.fillWidth: true; label: "Bands"; from: 3; to: 20; step: 1; unit: ""; displayScale: 1
                           value: card.param("bands"); onMoved: v => card.put("Wallpaper bands", "wallProceduralParams.bands", Math.round(v)) }
        CustomizerSlider { Layout.fillWidth: true; label: "Scale"; from: 0.3; to: 3; step: 0.05; unit: "×"; displayScale: 1
                           value: card.param("scale"); onMoved: v => card.put("Wallpaper scale", "wallProceduralParams.scale", Math.round(v * 100) / 100) }
        CustomizerChoice {
            text: "NEW RANDOM SCENE"
            hint: "Pick a new seed and hue"
            onPicked: {
                const next = Object.assign({}, card.params, { seed: 1 + Math.floor(Math.random() * 99), hue: Math.round(Math.random() * 360) })
                card.put("New random scene", "wallProceduralParams", next)
            }
        }
    }
}
