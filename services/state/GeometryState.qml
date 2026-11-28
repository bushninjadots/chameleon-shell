import QtQuick

QtObject {
    id: root

    readonly property var defaults: ({
        global: {
            fill: "solid",             // solid | glass | none
            border: "hairline",        // hairline | double-bevel | brackets | none
            cornerRadius: 4,           // px, clamped to min(value, w/2, h/2)
            chamferSize: 0,            // px, 0 = no cut
            chamferAngle: 45,          // degrees, 15–75
            borderSize: 1,
            opacity: 0.92,
            density: "compact",        // icon | compact | full
            blur: 16,
            visStyle: "strands",       // audio visualiser: waves bars mirror strands led spikes dots scope
            visColour: "gradient"      // gradient | accent | mono
        },
        bars: { top: {}, bottom: {} }, // bar-profile overrides of `global`
        windowFocus: { mode: "hairline", padding: 12 }, // legacy mirror of frame.activeFrameMode
        frame: {
            activeFrameMode: "brackets",    // none | brackets | hairline | double-bevel | stepped
            unfocusedFrameMode: "ticks",    // none | hairline | ticks
            linkFrameGeometry: true,        // inherit cornerRadius / chamferSize / chamferAngle / borderSize from global
            frameChamfer: 8,
            frameRadius: 0,
            frameStrokeWidth: 2,
            bracketLength: 16,
            showFrameTab: true,
            frameTabStyle: "clipped",       // clipped | minimal | pill
            showFrameCoords: true
        },
        hudLayout: "overlay",               // overlay | docked-perimeter
        bezel: {
            enabled: false,
            mode: "off",                    // off | hairline | solid | cockpit
            width: 10,                      // 0..24 px
            innerRadius: 10,                // 0..28 px
            innerChamfer: 0,                // 0..28 px
            vernierTicks: true,
            mergeBarsWithBezel: true,       // legacy: used only when frameModes has no entry (true → fused, false → floating)
            frameModes: {},                 // per bar: { top: "fused" | "tabs" | "floating", bottom: … }
            tabShoulder: "chamfer",         // chamfer | round | square — default tab shape in TABS mode
            tabDepth: 0,                    // 0 = the bar's height; px a tab hangs from the rim
            tabExtendTo: 0,                 // 0 = tabDepth + 22; depth a tab grows to on hover / event
            innerGap: 6,                    // 0..32 px between the inner cutout and tiled windows
            lockAcrossPresets: false        // true: loading a preset keeps this whole bezel block
        },
        cornerArc: {
            enabled: true,
            corner: "bottom-right",         // bottom-right | bottom-left | top-right | top-left
            mode: "hover-peek",             // docked | hover-peek | pinned
            defaultFace: "composite"        // composite | chrono | vinyl | calendar | notifications
        }
    })

    property var data: defaults

    function barValue(barId, key) {
        const bp = ((data.bars || {})[barId]) || {}
        if (bp[key] !== undefined) return bp[key]
        return (data.global || {})[key]
    }
}
