import QtQuick
import qs.services
import "vis/circuitVis.mjs" as V
import "vis/circuitVisPaint.mjs" as VP
import "vis/visShape.mjs" as VS
import "vis/visVisual.mjs" as VV

// SpectrumVis — the one audio visualiser, drawn by evil-disco's own code (vis/*.mjs, ported):
//   style:  waves · bars · mirror · strands · led · spikes · dots · scope
//           (default = SYS.CFG → HUD Frames & Presets → VISUALISER, geometry.global.visStyle)
//   colour: gradient (signal → nominal across the width; follows matugen) · accent (signal) · mono (text)
//           — never amber: warning is reserved for faults.
// Holds the cava stream only while `wanted`, on screen and not saving power (AudioService.spectrumUsers refcount), animates
// waves/strands only while live, and at rest draws a faint flat line. `levels` overrides the live audio
// (settings previews).
Canvas {
    id: root
    property string style: ShellState.barValue("top", "visStyle") || "strands"
    property string colourMode: ShellState.barValue("top", "visColour") || "gradient"
    property var levels: null                      // null = live audio
    property var customInks: null                  // optional explicit ink array override
    property bool preview: false                   // settings tiles: always draw (levels are a sample)
    property bool wanted: true                     // acquire the audio stream (false when a parent holds it)
    // optional { count, caps, weight, lean, bend } (vis/visShape.mjs; the desktop visualiser widget, bent in place). null / all
    // defaults: drawn exactly as the bar draws it
    property var shape: null
    property string visual: "original"             // desktop widgets: the Visual its marks are drawn in (vis/visVisual.mjs)
    onVisualChanged: requestPaint()
    // a tall face gets as many LED / dot rows as fit; the bar's strip keeps its own 5 / 4
    readonly property int rows: height < 60 ? 0 : style === "led" ? Math.round(height / 12) : style === "dots" ? Math.round(height / 10) : 0
    readonly property bool shaped: rows > 0 || shape !== null && !VS.isPlain(shape)
    readonly property var silence: []
    readonly property var lv: levels !== null ? levels : onScreen ? AudioService.spectrum : silence      // a hidden one hears nothing
    readonly property bool live: preview || lv.some(v => v > 0.02)
    property real t: 0
    property var peaks: []

    readonly property var inks: customInks && customInks.length > 0 ? customInks
                                 : colourMode === "prism" ? [String(Theme.prismPrimary), String(Theme.prismTertiary), String(Theme.prismSecondary), String(Theme.text)]
                                 : colourMode === "mono" ? [String(Theme.text)]
                                 : colourMode === "accent" ? [String(Theme.signal), String(Theme.text)]
                                 : [String(Theme.signal), String(Theme.nominal), String(Theme.text)]

    // ── stream refcount ──
    property bool holding: false
    readonly property bool shouldHold: wanted && levels === null && onScreen && !ContextProfile.lowMotion
    function sync() {
        if (shouldHold && !holding) { AudioService.spectrumUsers++; holding = true }
        else if (!shouldHold && holding) { AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1); holding = false }
    }
    onShouldHoldChanged: sync()
    Component.onCompleted: sync()
    Component.onDestruction: if (holding) AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1)

    // ── repaint ── (WS2: only while actually on screen: a hidden instance or a closed window costs no paints)
    readonly property bool onScreen: visible && width > 0 && !!Window.window && Window.window.visible
    onOnScreenChanged: if (onScreen) requestPaint()
    onLvChanged: {                                 // one paint per audio frame, which sways too (chameleon-45p)
        if (!onScreen) return
        if (sway.running) { t += 0.033; sway.restart() }
        requestPaint()
    }
    onStyleChanged: { peaks = []; requestPaint() }
    onColourModeChanged: requestPaint()
    onCustomInksChanged: requestPaint()
    onShapeChanged: { peaks = []; requestPaint() }
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Connections {
        target: Theme
        function onSignalChanged() { root.requestPaint() }
        function onNominalChanged() { root.requestPaint() }
        function onTextChanged() { root.requestPaint() }
        function onHairlineChanged() { root.requestPaint() }
        function onPrismPrimaryChanged() { root.requestPaint() }
        function onPrismSecondaryChanged() { root.requestPaint() }
        function onPrismTertiaryChanged() { root.requestPaint() }
    }
    Timer {                                        // waves / strands sway on when no audio frames come
        id: sway
        interval: root.preview ? 33 : 50; repeat: true
        running: root.onScreen && root.live && !Theme.reducedMotion
                 && (root.style === "waves" || root.style === "strands")
        onTriggered: { root.t += interval / 1000; root.requestPaint() }
    }

    onPaint: {
        const g = getContext("2d")
        g.reset()
        const w = width, h = height
        if (w <= 0 || h <= 0) return
        if (!live) {                               // at rest: a faint flat line
            g.globalAlpha = 0.35
            g.fillStyle = String(Theme.hairline)
            g.fillRect(0, Math.round(style === "bars" || style === "led" || style === "dots" ? h - 1 : h / 2), w, 1)
            return
        }
        const o = { t: t, peaks: peaks, layers: 3, samples: Math.max(24, Math.round(w / 3)), rows: rows }
        if (shaped) {
            const caps = VS.capsOn(style, shape)
            if (caps) peaks = VS.stepPeaks(style, lv, peaks, w, shape)
            const sops = VS.bendPlan(VV.dress(VS.shapedPlan(style, lv, w, h, o, shape, caps ? peaks : null), visual, h), w, h, shape)
            VP.paintOps(g, sops, inks, { gradient: [0, 0, w, 0], line: String(Theme.hairline) })
            return
        }
        if (style === "led") {
            const cols = Math.max(6, Math.round(w / 6))
            peaks = V.fallPeaks(lv, peaks, cols, 0.04)
            o.peaks = peaks
        }
        o.flat = visual === "original"
        const ops = VV.dress(VP.visPlan(style, lv, w, h, o), visual, h)
        VP.paintOps(g, ops, inks, { gradient: [0, 0, w, 0], line: String(Theme.hairline) })
    }
}
