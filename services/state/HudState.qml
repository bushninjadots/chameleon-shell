import QtQuick

QtObject {
    id: root

    readonly property var defaultHud: ({
        pet: { enabled: false,        // desk pet (modules/DeskPet.qml), off by default
               vitals: true,          // reacts to battery / CPU / Do Not Disturb (pet/PetVitalsHost.qml)
               music: true,           // bops while music plays
               messenger: true,       // wakes with a bubble when a herdr agent needs you (polls herdr while he is on)
               memory: { affection: 0, lastDay: 0, todayGain: 0 } },   // petting builds affection (PetVitals.js)
        // who rises on the desktop: "demon" or "cybergirl" (services/AshFigure.qml); girlThemed: she wears the wallpaper's colours, stay: she never sinks back
        sleeper: { desktop: true, lock: true, themed: true, who: "demon", girlThemed: false, stay: false },   // themed: in the wallpaper's colours, else pale; the figure of ash (lock/SleeperFigure.qml). Nothing shows until tools/sleeper-install.sh has put him in place
        // the album cover of the song that plays, in grains of ink on the desktop (services/media/AlbumInk.js: tidy). stay: song | while | wear | call;
        // from: player | ash | smoke; shape: cover | record | torn; size, x, y: parts of the screen; alone: the ash figure steps aside for it
        albumInk: { enabled: false, stay: "song", secs: 10, swap: "turn", from: "player", shape: "cover", size: 0.46, grain: 1.6, loose: 0.35, power: 1,
                    beat: true, themed: false, named: false, rest: false, alone: false, x: 0.3, y: 0.45 },
        desktopWidgets: ({}),
        lyricNudges: ({}),            // { "artist · title": seconds } for songs whose words run early or late (LyricsService)
        // widgets that hang from the screen frame (place: "frame"). makeRoom: they move out of the windows' way; match: a window alone
        // on a display lends the shell its colours (WindowMatch), and the widgets are there as seat says: over it, beside it or none
        // overFull: they come out over full screen
        // suit: a music player or a terminal alone brings the widgets that go with it; apps: { class: { room, set } } (frame/AppSuit.js)
        frameWidgets: { makeRoom: true, match: true, seat: "over", overFull: true, suit: true, apps: ({}) },
        codingWidgets: ({}),
        codingWidgetsAuto: true
    })

    readonly property var defaultHypr: ({
        owned: [],                              // the options chosen in the shell; the rest stays as your hyprland.lua has it (hypr/HyprOwned.js)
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
            rounding_power: 2,
            active_opacity: 1.0,
            inactive_opacity: 0.94,
            dim_inactive: false,
            dim_strength: 0.12,
            blur_enabled: true,
            blur_size: 6,
            blur_passes: 2,
            blur_vibrancy: 0.17,
            blur_noise: 0.01,
            blur_xray: false,
            shadow_enabled: true
        },
        hyprglass: {
            enabled: true,
            preset: "glass",
            blurStrength: 2.0,
            blurIterations: 3,
            refractionStrength: 1.2,
            chromaticAberration: 0.65,
            specularStrength: 0.85,
            glassOpacity: 0.92,
            noiseStrength: 0.0,
            layers: true
        },
        hyprimate: {
            enabled: false,
            windowStyle: "liquid",
            windowOpen: true,
            windowClose: true,
            windowMove: true,
            openDuration: 450,
            closeDuration: 400,
            moveDuration: 300,
            workspaceEnabled: false,
            workspaceStyle: "rotation",
            workspaceDuration: 500,
            cubeVariant: "solid",
            lavaVariant: "crust_plates",
            swarmSprite: "spider",
            swarmSpeed: 1400
        },
        animations: {
            enabled: true,
            speed: 1.0,
            followReducedMotion: true      // Reduced motion pauses Hyprland window animations too (services/Hypr.qml)
        },
        vrr: 0,
        workspaceLayouts: {}
    })

    property var hud: defaultHud
    property var hypr: defaultHypr
}
