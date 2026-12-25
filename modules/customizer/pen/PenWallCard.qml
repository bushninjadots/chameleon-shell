pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer
import "../../wallpaper/ProceduralCatalog.js" as Catalog

// PenWallCard — the procedural wallpapers, stored as layout.wallProcedural and layout.wallProceduralParams.
// DOT FIELD (style "faultline"): static dots from a seed (seed, hue, spread, saturation, scale).
// SILK WAVES: the live SilkField ribbons in a colour set you choose (Matugen, a preset palette, or three custom hues),
// with vividness and drift speed. KOI POND: koi drawn in text characters (modules/wallpaper/koi), with how many, their
// colours and their swim speed. ASCII: character-cell looks (modules/wallpaper/ascii) with their colours, characters, speed and
// cell size. "IMAGE" keeps the picked file.
CustomizerCard {
    id: card
    required property var ctx
    readonly property string style: (ShellState.layout || {}).wallProcedural || ""
    readonly property var params: (ShellState.layout || {}).wallProceduralParams || ({})
    // the dot field's defaults (ProceduralCatalog); a preset only lists what it changes
    readonly property var fallback: ({ seed: 39, hue: 13, hueSpread: 60, saturation: 0.86, scale: 1 })
    function param(k) { const v = Number(card.params[k]); return Number.isFinite(v) ? v : card.fallback[k] }
    function put(label, path, v) { card.ctx.risky(label, () => ShellState.set("layout", path, v)) }

    // Silk: the resolved colour set; "theme" shows Matugen's prism hues on the sliders
    readonly property var silk: Catalog.silk(card.params)
    readonly property var koi: Catalog.resolve("koi", card.params).koi
    readonly property var ascii: Catalog.ascii(card.params)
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
    badge: card.style === "ascii" ? "ASCII · " + card.ascii.look.toUpperCase() + " · " + card.ascii.palette.toUpperCase()
         : card.style === "koi" ? "KOI · " + card.koi.count + " · " + card.koi.palette.toUpperCase()
         : card.style === "silk" ? "SILK · " + card.silk.look.toUpperCase() + " · " + card.silk.palette.toUpperCase()
         : card.style ? "DOT FIELD · SEED " + card.param("seed") : "IMAGE"
    description: "Draw the desktop instead of using an image. Dot field is a still pattern of dots from a seed. Koi is a live pond of text-drawn koi: they come to look at the pointer, a left click sends in a cat paw, a right click feeds them. ASCII draws a scene in text characters (aurora, night sea, rain, galaxy and more) that the pointer stirs. Silk is live: a particle sea, flowing threads or ribbons of dots drift slowly, part around the pointer, glide when you switch workspace and move with your music (Music 0 turns that off). It pauses under a fullscreen window and with reduced motion."

    CustomizerPicker {
        showLabel: true
        label: qsTr("Procedural wallpaper")
        options: [ { v: "", t: "IMAGE" }, { v: "faultline", t: "DOT FIELD" }, { v: "silk", t: "SILK WAVES" }, { v: "koi", t: "KOI POND" }, { v: "ascii", t: "ASCII" } ]
        current: card.style
        onChose: v => card.put(v ? "Wallpaper " + (v === "faultline" ? "DOT FIELD" : String(v).toUpperCase()) : "Image wallpaper", "wallProcedural", v)
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        visible: card.style === "silk"
        CustomizerFlowPicker {
            showLabel: true
            label: qsTr("Silk look")
            options: [ { v: "sea", t: "PARTICLE SEA", hint: "Rolling ocean of dots" }, { v: "threads", t: "THREADS", hint: "Fine flowing dotted lines" },
                       { v: "ribbons", t: "RIBBONS", hint: "Four twisting silk ribbons" }, { v: "aurora", t: "AURORA", hint: "Vertical northern-light veils" },
                       { v: "contours", t: "CONTOURS", hint: "Slow map-like lines" }, { v: "vortex", t: "CURRENTS", hint: "Slow swirls of ink" } ]
            current: card.silk.look
            onChose: v => card.put("Silk look " + String(v).toUpperCase(), "wallProceduralParams", Object.assign({}, card.params, { look: v }))
        }
        CustomizerPicker {
            showLabel: true
            label: qsTr("Silk colours")
            options: [ { v: "theme", t: "THEME", hint: "Follow the wallpaper colours" }, { v: "ember", t: "EMBER" }, { v: "lagoon", t: "LAGOON" },
                       { v: "aurora", t: "AURORA" }, { v: "dusk", t: "DUSK" }, { v: "mono", t: "MONO" } ]
            current: card.silk.palette
            onChose: v => card.put("Silk colours " + String(v).toUpperCase(), "wallProceduralParams", Object.assign({}, card.params, { palette: v }))
        }
        CustomizerSlider { Layout.fillWidth: true; label: "Crest colour"; from: 0; to: 360; step: 1; unit: "°"; displayScale: 1; rainbow: true
                           value: card.hues.crest; onMoved: v => card.putHue("Silk crest colour", "crestHue", Math.round(v)) }
        CustomizerSlider { Layout.fillWidth: true; label: "Ribbon colour"; from: 0; to: 360; step: 1; unit: "°"; displayScale: 1; rainbow: true
                           value: card.hues.body; onMoved: v => card.putHue("Silk ribbon colour", "bodyHue", Math.round(v)) }
        CustomizerSlider { Layout.fillWidth: true; label: "Glow colour"; from: 0; to: 360; step: 1; unit: "°"; displayScale: 1; rainbow: true
                           value: card.hues.glow; onMoved: v => card.putHue("Silk glow colour", "glowHue", Math.round(v)) }
        CustomizerSlider { Layout.fillWidth: true; label: "Vividness"; from: 0; to: 1; step: 0.01
                           value: card.hues.vivid; onMoved: v => card.putHue("Silk vividness", "vivid", Math.round(v * 100) / 100) }
        CustomizerSlider { Layout.fillWidth: true; label: "Drift speed"; from: 0; to: 3; step: 0.05; unit: "×"; displayScale: 1
                           value: card.silk.speed; onMoved: v => card.put("Silk speed", "wallProceduralParams.speed", Math.round(v * 100) / 100) }
        CustomizerSlider { Layout.fillWidth: true; label: "Music reaction"; from: 0; to: 1.5; step: 0.05; unit: "×"; displayScale: 1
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
        visible: card.style === "koi"
        CustomizerPicker {
            showLabel: true
            label: qsTr("Koi colours")
            options: [ { v: "theme", t: "THEME", hint: "Markings in the wallpaper colours" }, { v: "classic", t: "CLASSIC" }, { v: "ogon", t: "OGON" },
                       { v: "sakura", t: "SAKURA" }, { v: "mono", t: "MONO" } ]
            current: card.koi.palette
            onChose: v => card.put("Koi colours " + String(v).toUpperCase(), "wallProceduralParams", Object.assign({}, card.params, { palette: v }))
        }
        CustomizerSlider { Layout.fillWidth: true; label: "Number of koi"; from: 1; to: 24; step: 1; unit: ""; displayScale: 1
                           value: card.koi.count; onMoved: v => card.put("Koi count", "wallProceduralParams.count", Math.round(v)) }
        CustomizerSlider { Layout.fillWidth: true; label: "Swim speed"; from: 0.25; to: 3; step: 0.05; unit: "×"; displayScale: 1
                           value: card.koi.speed; onMoved: v => card.put("Koi speed", "wallProceduralParams.speed", Math.round(v * 100) / 100) }
        CustomizerSlider { Layout.fillWidth: true; label: "Cell size"; from: 0.7; to: 1.6; step: 0.05; unit: "×"; displayScale: 1
                           value: card.koi.cell; onMoved: v => card.put("Koi cell size", "wallProceduralParams.cell", Math.round(v * 100) / 100) }
        // frames a second on a bare desktop (the GPU draws every cell; ~15% of a core at 30, ~25% at 60 for one 1080p screen)
        CustomizerPicker {
            showLabel: true
            label: qsTr("Koi frame rate")
            options: [ { v: 30, t: "30 FPS" }, { v: 45, t: "45 FPS" }, { v: 60, t: "60 FPS", hint: "Smoothest, about twice the CPU" } ]
            current: Catalog.resolve("koi", card.params).fps
            onChose: v => card.put("Koi frame rate " + v, "wallProceduralParams.fps", Number(v))
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        visible: card.style === "ascii"
        CustomizerFlowPicker {
            showLabel: true
            label: qsTr("ASCII look")
            options: Catalog.ASCII_LOOKS.map(l => ({ v: l.key, t: l.label, hint: l.hint }))
            current: card.ascii.look
            onChose: v => card.put("ASCII look " + String(v).toUpperCase(), "wallProceduralParams", Object.assign({}, card.params, { look: v }))
        }
        CustomizerFlowPicker {
            showLabel: true
            label: qsTr("ASCII colours")
            options: Catalog.ASCII_PALETTE_KEYS.map(k => ({ v: k, t: k === "look" ? "LOOK" : k === "theme" ? "THEME" : Catalog.ASCII_PALETTES[k].label,
                                                            hint: k === "look" ? "The look's own colours" : k === "theme" ? "Follow the wallpaper colours" : "" }))
            current: card.ascii.palette
            onChose: v => card.put("ASCII colours " + String(v).toUpperCase(), "wallProceduralParams", Object.assign({}, card.params, { palette: v }))
        }
        CustomizerPicker {
            showLabel: true
            label: qsTr("ASCII characters")
            options: Catalog.ASCII_CHARSET_KEYS.map(k => ({ v: k, t: k === "look" ? "LOOK" : Catalog.ASCII_CHARSETS[k].label }))
            current: card.ascii.charset
            onChose: v => card.put("ASCII characters " + String(v).toUpperCase(), "wallProceduralParams", Object.assign({}, card.params, { charset: v }))
        }
        CustomizerPicker {
            showLabel: true
            label: qsTr("ASCII cell size")
            options: [ { v: "sm", t: "S" }, { v: "md", t: "M" }, { v: "lg", t: "L" }, { v: "xl", t: "XL" } ]
            current: card.ascii.cellSize
            onChose: v => card.put("ASCII cell size " + String(v).toUpperCase(), "wallProceduralParams.cellSize", v)
        }
        CustomizerSlider { Layout.fillWidth: true; label: "Speed"; from: 0; to: 3; step: 0.05; unit: "×"; displayScale: 1
                           value: card.ascii.speed; onMoved: v => card.put("ASCII speed", "wallProceduralParams.speed", Math.round(v * 100) / 100) }
        CustomizerSlider { Layout.fillWidth: true; label: "Density"; from: 0.25; to: 2; step: 0.05; unit: "×"; displayScale: 1
                           value: card.ascii.density; onMoved: v => card.put("ASCII density", "wallProceduralParams.density", Math.round(v * 100) / 100) }
        CustomizerPicker {
            showLabel: true
            label: qsTr("ASCII frame rate")
            options: [ { v: 20, t: "20 FPS" }, { v: 30, t: "30 FPS" }, { v: 60, t: "60 FPS", hint: "Smoothest, about twice the CPU" } ]
            current: Catalog.resolve("ascii", card.params).fps
            onChose: v => card.put("ASCII frame rate " + v, "wallProceduralParams.fps", Number(v))
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        visible: card.style !== "silk" && card.style !== "koi" && card.style !== "ascii"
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
        CustomizerSlider { Layout.fillWidth: true; label: "Pattern size"; from: 0.3; to: 3; step: 0.05; unit: "×"; displayScale: 1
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
