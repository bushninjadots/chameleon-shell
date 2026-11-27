pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Theme — color tokens + type scale. Everything visual reads colors from here, never hardcoded hex.
// Source: ShellState.theme.tokens, or the Matugen output when theme.source == "matugen" (file present).
// HSL overrides (hue shift in degrees, saturation/contrast in -1..1) apply on top.
Singleton {
    id: root

    readonly property var t: ShellState.theme.tokens || {}
    readonly property var hsl: ShellState.theme.hsl || {}
    readonly property var mat: matugenData

    function pick(name) {
        if (ShellState.theme.source === "matugen" && mat) {
            if (mat[name]) return mat[name]
            if (mat.colors && mat.colors[name]) return mat.colors[name]
        }
        return t[name]
    }
    function shift(c, isAccent) {
        const h = hsl.hue || 0, s = hsl.saturation || 0, k = hsl.contrast || 0
        if (!h && !s && !k) return c
        let hue = c.hslHue < 0 ? 0 : c.hslHue, sat = c.hslSaturation, lig = c.hslLightness
        if (isAccent) { hue = ((hue * 360 + h) % 360 + 360) % 360 / 360; sat = Math.max(0, Math.min(1, sat * (1 + s))) }
        lig = Math.max(0, Math.min(1, 0.5 + (lig - 0.5) * (1 + k)))
        return Qt.hsla(hue, sat, lig, c.a)
    }
    function tok(name, accent) { return shift(Qt.color(pick(name) || "#FF00FF"), accent === true) }

    // surfaces
    readonly property color base: tok("chassisBase")
    readonly property color surface: tok("chassisSurface")
    readonly property color elevated: tok("chassisElevated")
    readonly property color hairline: tok("strokeHairline")
    // text
    readonly property color text: tok("textPrimary")
    readonly property color textSecondary: Qt.rgba(text.r, text.g, text.b, 0.65)
    readonly property color muted: tok("textMuted")
    // accents — semantic, never swap: signal = focus/selection, nominal = healthy/ON, warning = faults (+stripes +[!])
    readonly property color signal: tok("accentSignal", true)
    readonly property color nominal: tok("accentNominal", true)
    readonly property color warning: tok("accentWarning")   // never hue-shifted: warnings stay amber (semantic rule)

    // panel fill for a fill mode + opacity
    function fill(mode, opacity) {
        if (mode === "none") return "transparent"
        const a = mode === "glass" ? Math.min(opacity, 0.85) : opacity
        return Qt.rgba(base.r, base.g, base.b, a)
    }

    // type
    readonly property string font: "JetBrains Mono"
    readonly property var fontFeatures: ({ "tnum": 1 })
    readonly property int sizeXs: 8
    readonly property int sizeSm: 9
    readonly property int sizeMd: 11
    readonly property int sizeLg: 12
    readonly property int sizeXl: 18

    // Matugen output (optional). Expected keys match the token names above.
    property var matugenData: null
    FileView {
        path: (ShellState.theme.matugenPath || "").replace(/^~/, Quickshell.env("HOME"))
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.matugenData = JSON.parse(text()) } catch (e) { root.matugenData = null } }
        onLoadFailed: root.matugenData = null
    }
}
