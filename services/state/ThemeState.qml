import QtQuick

QtObject {
    id: root

    readonly property var defaults: ({
        source: "matugen",             // "static" | "matugen"
        matugenPath: "~/.cache/matugen/chameleon.json",
        matugenScheme: "auto",
        mode: "dark",                  // dark | light | auto (auto: light on bright wallpapers; services/Theme.qml isLight)
        hudContrast: "auto",           // auto | scrim | dark | light
        motion: "m3",                  // m3 | snappy | fluid | bouncy | smooth | fade | pop | zoom
        reducedMotion: false,
        windowInk: true,               // Inkform on app windows opening / closing (modules/WindowInk.qml)
        windowInkOriginal: false,      // its app-icon dots in the icon's own colours instead of the theme's
        windowInkMove: true,           // ink re-outline pulse when a window moves or toggles float/tile
        windowInkWorkspace: true,      // directional Inkform sweep on workspace switch
        palette: "oklch",              // "oklch": perceptual chassis steps, signal apart from the prism, prism hues kept apart | "classic" (HSL, as before)
        colorStyle: "original",
        glassOptics: "refract",        // Glass: "liquid" (curved lens) | "refract" (wallpaper lensing at the edge) | "bevel" (specular bevel only, lighter)
        fetchAnim: true,               // Cham's animated fastfetch logo (integrations/dropdown/cham-fetch.py); off = the still Cheshire frame
        hsl: { hue: 0, saturation: 0, contrast: 0 },
        fonts: { ui: "JetBrains Mono", display: "JetBrains Mono", mono: "JetBrains Mono" },   // theme presets (Neon Noir, Overcast Relay) may swap families
        tokens: {
            chassisBase: "#111214", chassisSurface: "#1C1E22", chassisElevated: "#25282E",
            strokeHairline: "#38E5E5E5", textPrimary: "#F2F2F0", textMuted: "#7A7E85",
            accentSignal: "#FF4D29", accentNominal: "#B8FF2C", accentWarning: "#FFB800"
        },
        // the fixed palette in light mode (wallpaper colours off); a look that locks its own palette stays as it is
        lightTokens: {
            chassisBase: "#E9EAEC", chassisSurface: "#F2F3F4", chassisElevated: "#FBFBFC",
            strokeHairline: "#2E1A1C1E", textPrimary: "#1A1C1E", textMuted: "#5A5E66",
            accentSignal: "#C4321A", accentNominal: "#3F7F00", accentWarning: "#9A6700"
        }
    })

    property var data: defaults
}
