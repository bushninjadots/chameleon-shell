import QtQuick

QtObject {
    id: root

    readonly property var defaultHud: ({
        multiWindow: false,           // frame every window on the workspace, not just the focused one
        pet: { enabled: false },      // desk pet (modules/DeskPet.qml), off by default
        frames: {
            sys_diag:         { visible: false, x: 64,   y: 140, style: "cockpit" },
            net_link:         { visible: false, x: 64,   y: 420, style: "double-bevel" },
            audio_spec:       { visible: false, x: 1500, y: 140, style: "brackets" },
            optical_gauge:    { visible: false, x: 1500, y: 420, style: "cockpit" },
            workspace_matrix: { visible: false, x: 1500, y: 700, style: "hairline" }
        }
    })

    readonly property var defaultDecals: ({
        showGrid: true,
        showCrosshairs: true,
        showTopLeft: true,
        showTopRight: true,
        showBottomLeft: true,
        showBottomRight: true,
        showRuler: true,
        stampStyle: "code128",         // code128 | datamatrix | serial-tag | reticle | custom-text
        customLabel: "CHAMELEON // 01",
        scale: 1.0,
        offsets: {
            topLeft: { dx: 0, dy: 0 },
            topRight: { dx: 0, dy: 0 },
            bottomLeft: { dx: 0, dy: 0 },
            bottomRight: { dx: 0, dy: 0 }
        }
    })

    readonly property var defaultHypr: ({
        layout: "dwindle",                      // scrolling | dwindle | master
        scrolling: {
            direction: "right",                 // right | left | down | up
            column_width: 0.65,
            fullscreen_on_one_column: true,
            focus_fit_method: 0,                // 0 center | 1 fit
            follow_focus: true,
            wrap_focus: true,
            explicit_column_widths: "0.333, 0.5, 0.667, 1.0"
        },
        dwindle: {
            preserve_split: true
        },
        master: {
            mfact: 0.55,
            orientation: "left"
        },
        decoration: {
            gaps_in: 6,
            gaps_out: 12,
            border_size: 1,
            rounding: 4,
            active_opacity: 1.0,
            inactive_opacity: 0.94,
            dim_inactive: false,
            dim_strength: 0.12,
            blur_enabled: true,
            blur_size: 6,
            blur_passes: 2,
            shadow_enabled: true
        },
        animations: {
            enabled: true,
            speed: 1.0
        },
        vrr: 0,
        workspaceLayouts: {}
    })

    property var hud: defaultHud
    property var decals: defaultDecals
    property var hypr: defaultHypr
}
