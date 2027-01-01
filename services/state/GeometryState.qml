import QtQuick

QtObject {
    id: root

    readonly property var defaults: ({
        global: {
            fill: "solid",             // solid | glass | none
            border: "hairline",        // hairline | double-bevel | stepped | accent | glow | dashed | none
            cornerRadius: 4,           // px, clamped to min(value, w/2, h/2)
            chamferSize: 0,            // px, 0 = no cut
            chamferAngle: 45,          // degrees, 15–75
            borderSize: 1,
            opacity: 0.92,
            buttonStyle: "",           // "" like the bar | tile | glass | blade | disc | key | light | segments | outline (modules/bar/Plates.js)
            density: "compact",        // icon | compact | full
            barWords: "plain",         // the bar's own words: plain ("No media") | capitals ("NO MEDIA", the cockpit looks). Never your titles and names
            prismRim: false,           // Wave 1 prismatic chrome rim on bars (design/master-spec.md §2.2)
            liquidGauges: false,       // battery + volume chips hold liquid that sloshes when they move (Bar Lab)
            dayRibbon: false,          // the top bar's surface is today's 24 h timeline: past lit, now marker, hour ticks
            dayRibbonStyle: "prism",   // prism | rail | solar
            focusFold: true,           // Focus (Do Not Disturb) folds the top bar's sides into the centre island
            visStyle: "strands",       // audio visualiser: waves bars mirror strands led spikes dots scope
            visColour: "gradient"      // gradient | accent | mono
        },
        bars: { top: {}, bottom: {} }, // bar-profile overrides of `global`
        dotVisualizer: {},
        windowFocus: { mode: "hairline", padding: 6 },  // legacy mirror of frame.activeFrameMode
        frame: {
            activeFrameMode: "hairline",    // none | hairline | double-bevel | stepped (quiet by default; presets opt in)
            unfocusedFrameMode: "none",     // none | hairline
            linkFrameGeometry: true,        // inherit cornerRadius / chamferSize / chamferAngle / borderSize from global
            frameChamfer: 8,
            frameRadius: 0,
            frameStrokeWidth: 2,
            showFrameTab: false,            // nameplate + class chip (opt-in)
            frameTabStyle: "clipped",      // clipped | minimal | pill
            litEdge: {                      // a lit line along the focused window's edge (modules/WindowLitEdge.qml)
                enabled: false,
                edge: "bottom",             // bottom | top | left | right | all
                color: "window",            // window (like the frame's line) | rim (wallpaper) | signal
                glow: 6,                    // 0..12 px
                thickness: 2,               // 1..4 px
                inset: 16,                  // 0..64 px dark at each end, on top of the window's rounding
                showUnfocused: false,       // a dim one on the other windows
                music: false                // the glow moves with what is playing
            }
        },
        bezel: {
            enabled: false,
            mode: "off",                    // off | hairline | solid | cockpit
            width: 10,                      // 0..24 px
            innerRadius: 10,                // 0..28 px
            innerChamfer: 0,                // 0..28 px
            mergeBarsWithBezel: true,       // legacy: used only when frameModes has no entry (true → fused, false → floating)
            frameModes: {},                 // per bar: { top: "fused" | "tabs" | "floating", bottom: … }
            tabShoulder: "chamfer",         // chamfer | round | square — default tab shape in TABS mode
            tabDepth: 0,                    // 0 = the bar's height; px a tab hangs from the rim
            tabExtendTo: 0,                 // 0 = tabDepth + 22; depth a tab grows to on hover / event
            innerGap: 7,                    // 0..32 px between the inner cutout and tiled windows
            lockAcrossPresets: false        // true: loading a preset keeps this whole bezel block
        },
        frameMusic: {
            enabled: false,                 // the screen frame moves with music (modules/FrameMusicLayer.qml); needs the bezel
            edges: ["top", "right", "bottom", "left"],
            depth: 142,                     // px inward reach per edge (24..600)
            span: 1.0,                      // 0..1 fraction of each edge covered
            position: 0.5,                  // 0..1 anchor along each edge
            taper: 0.0,                     // 0..0.5 soft fade at unjoined endpoints
            join: "auto",                   // auto | separate
            cornerBlend: 0.62,              // 0..1 smooth-min corner joining radius
            flow: "clockwise",              // clockwise | counterclockwise
            material: "silk",               // silk | aurora | contour | liquid
            shape: "flow",                  // flow | ribbon | cells | filament
            effect: "clean",                // clean | shimmer | echo | prism | bloom | caustic | afterglow
            effectStrength: 0.38,
            colorMode: "flow",              // flow | spectrum | pulse | static
            colorSpeed: 0.35,
            thickness: 0.22,
            detail: 0.42,
            bodyOpacity: 0.32,
            crestStrength: 0.9,
            glow: 0.52,
            glowSpread: 0.48,
            audioRange: 0.78,
            bassDrive: 0.88,
            trebleDrive: 0.68,
            transientStrength: 0.9,
            beatGlow: 0.64,
            compression: 0.12,
            sensitivity: 1.0,
            idleMotion: 0.14,
            idleMode: "ambient",            // ambient (still, a little raised) | hidden
            restPresence: 0.58,
            motionSpeed: 1.0,
            attack: 1.05,
            release: 0.82,
            smoothing: 2,
            profile: "flat",                // flat | bass | warm | vocal | treble | smile
            accentStrength: 0.7,
            opacity: 0.92,
            layer: "bottom",                // bottom | top
            // the frame's own effects, with or without the swell (components/FrameFx.qml); strengths are 0..1
            drops: false, dropsAmount: 0.5, dropsSize: 0.5,         // drops break off on a heavy beat
            living: false, livingStrength: 0.6,                     // the edge reaches for the pointer and a floating window
            lightning: false, lightningStrength: 0.6,
            songSpark: false, songSparkStrength: 0.7,               // a spark walks once round the frame per song
            coverColors: false,                                     // the album cover's colours in place of the theme's
            alerts: false, alertsStrength: 0.6,                     // a notification runs through the frame to its card
            batteryDrain: false, batteryFrom: 0.3                   // on battery, the light sinks from this charge down
        }
    })

    property var data: defaults

    function barValue(barId, key) {
        const bid = barId === "corner" ? "top" : barId
        const bp = ((data.bars || {})[bid]) || {}
        if (bp[key] !== undefined) return bp[key]
        return (data.global || {})[key]
    }
}
