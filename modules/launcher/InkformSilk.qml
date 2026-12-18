pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// InkformSilk — a faint SilkField under the Inkform launcher (layout.launcherSilk: "off" | "on" | "music").
// Each keystroke sends a wave (typing → right, deleting → left), the pointer stirs it anywhere on the stage, and
// "music" lets the audio spectrum swell it (cava runs only while the launcher is open: AudioService.spectrumUsers).
// Calm by design: low chroma, the signal's hue avoided so focus colours stay the brightest thing on screen.
SilkField {
    id: root
    property bool advancing: true
    required property bool shown
    property string query: ""
    property real openT: 1
    readonly property string mode: (ShellState.layout || {}).launcherSilk || "on"
    readonly property bool live: root.shown && root.mode !== "off" && !Theme.reducedMotion
        && ((ShellState.layout || {}).inkBackdrop || "ribbons") !== "off"
    readonly property bool listening: root.live && root.mode === "music"

    visible: root.live && width > 0 && height > 0
    opacity: 0.55 * root.openT
    chroma: 0.85
    // The ribbon is the wallpaper's own Matugen palette, read straight from the Matugen output: a look that locks the
    // shell's colours (source: static) no longer tints it with that look's palette. avoidHue is off because the old
    // guard faded any hue near the signal to 15% saturation, greying the whole ribbon on single-hue wallpapers.
    readonly property var wall: { const m = Theme.matugenData || ({}); return Theme.isLight && m.light ? m.light : m }   // light mode: the light block
    function wallColor(key, fallbackKey) {
        const m = root.wall
        let v = m[key] || (m.colors && m.colors[key])
        if (!v && fallbackKey) v = m[fallbackKey] || (m.colors && m.colors[fallbackKey])
        return v ? Qt.color(String(v)) : null
    }
    readonly property color wallBase: {
        const m = root.wall
        const raw = m.chassisBase || (m.colors && m.colors.chassisBase)
        const c = raw ? Qt.color(String(raw)) : Theme.base
        return Qt.rgba(c.r, c.g, c.b, 0.30)          // the wallpaper's chassis at ~30%, not an opaque slab
    }
    colors: root.wallColor("prismPrimary") ? ({
        crest: root.wallColor("prismPrimary"),
        body: root.wallColor("prismSecondary", "prismPrimary"),
        glow: root.wallColor("prismTertiary", "prismPrimary"),
        base: root.wallBase
    }) : null
    avoidHue: -1
    mousePos: Qt.vector2d(hover.point.position.x, hover.point.position.y)

    property int _lastLen: 0
    onQueryChanged: {
        const n = root.query.length
        if (root.live && n !== root._lastLen) root.kick(n > root._lastLen ? 1 : -1)
        root._lastLen = n
    }

    HoverHandler { id: hover; enabled: root.live; blocking: false }

    property bool _registered: false
    onListeningChanged: {
        if (root.listening === root._registered) return
        root._registered = root.listening
        AudioService.spectrumUsers += root.listening ? 1 : -1
    }
    Component.onDestruction: if (root._registered) AudioService.spectrumUsers -= 1

    function _band(s, a, b) { let t = 0; for (let i = a; i < b; i++) t += Number(s[i]) || 0; return t / Math.max(1, b - a) }
    FrameAnimation {
        running: root.visible && (root.advancing || (root.listening && MprisService.playing))
        onTriggered: {
            const k = Math.min(3, frameTime * 60)
            root.time += frameTime
            root.mouseStrength += ((hover.hovered ? 1 : 0) - root.mouseStrength) * (1 - Math.pow(0.9, k))
            const s = root.listening ? AudioService.spectrum || [] : []
            const f = 1 - Math.pow(0.8, k), a = root.audio
            root.audio = Qt.vector4d(a.x + (root._band(s, 0, 5) - a.x) * f, a.y + (root._band(s, 5, 16) - a.y) * f,
                                     a.z + (root._band(s, 16, 32) - a.z) * f, 0)
        }
    }
}
