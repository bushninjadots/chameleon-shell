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
            density: "compact",        // icon | compact | full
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
            frameTabStyle: "clipped"       // clipped | minimal | pill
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
            innerGap: 6,                    // 0..32 px between the inner cutout and tiled windows
            lockAcrossPresets: false        // true: loading a preset keeps this whole bezel block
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
