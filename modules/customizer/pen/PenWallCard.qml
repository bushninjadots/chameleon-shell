pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer
import "../../wallpaper/ProceduralCatalog.js" as Catalog

// PenWallCard — the procedural wallpapers, stored as layout.wallProcedural and layout.wallProceduralParams.
// FAULTLINE DOTS: static dot field from a seed (seed, hue, spread, saturation, scale).
// SILK WAVES: the live SilkField ribbons in a colour set you choose (Matugen, a preset palette, or three custom hues),
// with vividness and drift speed. "IMAGE" keeps the picked file.
CustomizerCard {
    id: card
    required property var ctx
    readonly property string style: (ShellState.layout || {}).wallProcedural || ""
    readonly property var params: (ShellState.layout || {}).wallProceduralParams || ({})
    // the Faultline entry's defaults (ProceduralCatalog); a preset only lists what it changes
    readonly property var fallback: ({ seed: 39, hue: 13, hueSpread: 60, saturation: 0.86, scale: 1 })
    function param(k) { const v = Number(card.params[k]); return Number.isFinite(v) ? v : card.fallback[k] }
    function put(label, path, v) { card.ctx.risky(label, () => ShellState.set("layout", path, v)) }

    // Silk: the resolved colour set; "theme" shows Matugen's prism hues on the sliders
    readonly property var silk: Catalog.silk(card.params)
    function themeHue(c, fb) { return c.hslHue >= 0 ? Math.round(c.hslHue * 360) : fb }
    readonly property var hues: card.silk.theme
        ? ({ crest: card.themeHue(Theme.prismPrimary, 32), body: card.themeHue(Theme.prismSecondary, 8), glow: card.themeHue(Theme.prismTertiary, 345),
             vivid: Number.isFinite(Number(card.params.vivid)) ? Number(card.params.vivid) : 0.8 })
        : card.silk
    // moving one hue makes the set custom, seeded from what is on screen now
    function putHue(label, key, v) {
        const next = Object.assign({}, card.params, { palette: "custom", crestHue: card.hues.crest, bodyHue: card.hues.body,
                                                      glowHue: card.hues.glow, vivid: card.hues.vivid })
        next[key] = v
        card.put(label, "wallProceduralParams", next)
    }

    title: "Procedural wallpaper"
    open: false
    badge: card.style === "silk" ? "SILK · " + card.silk.look.toUpperCase() + " · " + card.silk.palette.toUpperCase()
         : card.style ? card.style.toUpperCase() + " · SEED " + card.param("seed") : "IMAGE"
    description: "Draw the desktop instead of using an image. Faultline is a still dot field from a seed. Silk is live: a particle sea, flowing threads or ribbons of dots drift slowly, part around the pointer, glide when you switch workspace and move with your music (Music 0 turns that off). It pauses under a fullscreen window and with reduced motion."

    CustomizerPicker {
        label: qsTr("Procedural wallpaper")
        options: [ { v: "", t: "IMAGE" }, { v: "faultline", t: "FAULTLINE DOTS" }, { v: "silk", t: "SILK WAVES" } ]
        current: card.style
        onChose: v => card.put(v ? "Wallpaper " + String(v).toUpperCase() : "Image wallpaper", "wallProcedural", v)
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        visible: card.style === "silk"
        CustomizerFlowPicker {
            label: qsTr("Silk look")
            options: [ { v: "sea", t: "PARTICLE SEA", hint: "Rolling ocean of dots" }, { v: "threads", t: "THREADS", hint: "Fine flowing dotted lines" },
                       { v: "ribbons", t: "RIBBONS", hint: "Four twisting silk ribbons" }, { v: "aurora", t: "AURORA", hint: "Vertical northern-light veils" },
                       { v: "contours", t: "CONTOURS", hint: "Breathing liquid-ink isolines" }, { v: "vortex", t: "CURRENTS", hint: "Domain-warped ink eddies" } ]
            current: card.silk.look
            onChose: v => card.put("Silk look " + String(v).toUpperCase(), "wallProceduralParams", Object.assign({}, card.params, { look: v }))
        }
        CustomizerPicker {
            label: qsTr("Silk colours")
            options: [ { v: "theme", t: "THEME", hint: "Follow the Matugen colours" }, { v: "ember", t: "EMBER" }, { v: "lagoon", t: "LAGOON" },
                       { v: "aurora", t: "AURORA" }, { v: "dusk", t: "DUSK" }, { v: "mono", t: "MONO" } ]
            current: card.silk.palette
            onChose: v => card.put("Silk colours " + String(v).toUpperCase(), "wallProceduralParams", Object.assign({}, card.params, { palette: v }))
        }
        CustomizerSlider { Layout.fillWidth: true; label: "Crest"; from: 0; to: 360; step: 1; unit: "°"; displayScale: 1; rainbow: true
                           value: card.hues.crest; onMoved: v => card.putHue("Silk crest colour", "crestHue", Math.round(v)) }
        CustomizerSlider { Layout.fillWidth: true; label: "Ribbon"; from: 0; to: 360; step: 1; unit: "°"; displayScale: 1; rainbow: true
                           value: card.hues.body; onMoved: v => card.putHue("Silk ribbon colour", "bodyHue", Math.round(v)) }
        CustomizerSlider { Layout.fillWidth: true; label: "Glow"; from: 0; to: 360; step: 1; unit: "°"; displayScale: 1; rainbow: true
                           value: card.hues.glow; onMoved: v => card.putHue("Silk glow colour", "glowHue", Math.round(v)) }
        CustomizerSlider { Layout.fillWidth: true; label: "Vividness"; from: 0; to: 1; step: 0.01
                           value: card.hues.vivid; onMoved: v => card.putHue("Silk vividness", "vivid", Math.round(v * 100) / 100) }
        CustomizerSlider { Layout.fillWidth: true; label: "Drift speed"; from: 0; to: 3; step: 0.05; unit: "×"; displayScale: 1
                           value: card.silk.speed; onMoved: v => card.put("Silk speed", "wallProceduralParams.speed", Math.round(v * 100) / 100) }
        CustomizerSlider { Layout.fillWidth: true; label: "Music"; from: 0; to: 1.5; step: 0.05; unit: "×"; displayScale: 1
                           value: card.silk.music; onMoved: v => card.put("Silk music reactivity", "wallProceduralParams.music", Math.round(v * 100) / 100) }
        CustomizerChoice {
            text: "SHUFFLE COLOURS"
            hint: "Three new hues"
            onPicked: {
                const h = Math.round(Math.random() * 360)
                const next = Object.assign({}, card.params, { palette: "custom", crestHue: h, bodyHue: (h + 150 + Math.round(Math.random() * 60)) % 360,
                                                              glowHue: (h + 300 + Math.round(Math.random() * 40)) % 360 })
                card.put("Shuffle silk colours", "wallProceduralParams", next)
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        visible: card.style !== "silk"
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
